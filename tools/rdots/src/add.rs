//! `rdots add …` and `rdots list`: small, idempotent edits to the files the
//! dotfiles already use. Every edit is a whole-file atomic rewrite, and an
//! entry that is already present is reported and left alone.

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::{Context, Result, bail};

use crate::repo::{home, pretty};

const SECTION: &str = "# ── Added by rdots";
const ZSH: &str = "home/zsh/.config/zsh";

/// The header line, padded with rules to 80 columns like the files' own headers.
fn section_header() -> String {
    let fill = 80usize.saturating_sub(SECTION.chars().count() + 1);
    format!("{SECTION} {}", "─".repeat(fill))
}

// ── File editing ──────────────────────────────────────────────────────────────

fn read(path: &Path) -> Result<String> {
    if path.exists() {
        fs::read_to_string(path).with_context(|| format!("reading {}", pretty(path)))
    } else {
        Ok(String::new())
    }
}

/// Write via a temp file and rename, so an interrupted run never leaves a
/// half-written Brewfile. Symlinked targets are resolved first so the link
/// itself survives, and the file mode is kept.
fn write_atomic(path: &Path, text: &str) -> Result<()> {
    let target = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
    if let Some(parent) = target.parent() {
        fs::create_dir_all(parent)?;
    }
    let name = target.file_name().context("path has no file name")?.to_string_lossy();
    let tmp = target.with_file_name(format!(".{name}.rdots.tmp"));
    fs::write(&tmp, text)?;
    if let Ok(meta) = fs::metadata(&target) {
        fs::set_permissions(&tmp, meta.permissions())?;
    }
    fs::rename(&tmp, &target).with_context(|| format!("writing {}", pretty(&target)))
}

fn lines_of(text: &str) -> Vec<String> {
    text.lines().map(String::from).collect()
}

fn join(lines: &[String]) -> String {
    let mut s = lines.join("\n");
    s.push('\n');
    s
}

fn trim_trailing_blank(lines: &mut Vec<String>) {
    while lines.last().is_some_and(|l| l.trim().is_empty()) {
        lines.pop();
    }
}

/// Insert at the end of the "Added by rdots" section, creating it at the end
/// of the file the first time. Hand-written sections are never touched.
fn insert_in_section(text: &str, block: &str) -> String {
    let mut lines = lines_of(text);
    if let Some(h) = lines.iter().position(|l| l.starts_with(SECTION)) {
        let end = lines[h + 1..]
            .iter()
            .position(|l| l.starts_with("# ──"))
            .map_or(lines.len(), |i| h + 1 + i);
        let mut at = end;
        while at > h + 1 && lines[at - 1].trim().is_empty() {
            at -= 1;
        }
        for (k, l) in block.lines().enumerate() {
            lines.insert(at + k, l.to_string());
        }
    } else {
        trim_trailing_blank(&mut lines);
        if !lines.is_empty() {
            lines.push(String::new());
        }
        lines.push(section_header());
        lines.extend(lines_of(block));
    }
    join(&lines)
}

/// Plain append, for module files and ~/.zshrc.local which have no sections.
fn append(text: &str, block: &str) -> String {
    let mut lines = lines_of(text);
    trim_trailing_blank(&mut lines);
    if !lines.is_empty() {
        lines.push(String::new());
    }
    lines.extend(lines_of(block));
    join(&lines)
}

/// `entry` padded so its comment lines up with the column the file already uses.
fn with_note(entry: &str, note: Option<&str>, col: usize) -> String {
    match note {
        Some(n) if entry.chars().count() < col => format!("{entry:<col$}# {n}"),
        Some(n) => format!("{entry} # {n}"),
        None => entry.to_string(),
    }
}

fn check_name(kind: &str, name: &str) -> Result<()> {
    let ok = !name.is_empty()
        && !name.starts_with('-')
        && name.chars().all(|c| c.is_ascii_alphanumeric() || "@/._:+-".contains(c));
    if !ok {
        bail!("invalid {kind} name {name:?}");
    }
    Ok(())
}

// ── Brewfile ──────────────────────────────────────────────────────────────────

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum BrewKind {
    Tap,
    Brew,
    Cask,
}

impl BrewKind {
    fn word(self) -> &'static str {
        match self {
            BrewKind::Tap => "tap",
            BrewKind::Brew => "brew",
            BrewKind::Cask => "cask",
        }
    }
}

/// `brew "jq"   # note` → ("brew", "jq")
fn parse_brew_line(line: &str) -> Option<(&str, &str)> {
    let line = line.trim_start();
    let (word, rest) = line.split_once(char::is_whitespace)?;
    if !["tap", "brew", "cask", "mas", "vscode"].contains(&word) {
        return None;
    }
    let rest = rest.trim_start().strip_prefix('"')?;
    Some((word, &rest[..rest.find('"')?]))
}

fn brewfile(dir: &Path, local: bool) -> Result<PathBuf> {
    Ok(if local { home()?.join(".Brewfile.local") } else { dir.join("Brewfile") })
}

/// Taps go after the last existing tap (or above the first package) so the
/// Brewfile keeps its "taps first" shape; packages go in the rdots section.
fn insert_tap(text: &str, line: &str) -> String {
    let mut lines = lines_of(text);
    let is = |w: &str, l: &str| parse_brew_line(l).is_some_and(|(k, _)| k == w);
    if let Some(i) = lines.iter().rposition(|l| is("tap", l)) {
        lines.insert(i + 1, line.to_string());
    } else if let Some(i) = lines.iter().position(|l| is("brew", l) || is("cask", l)) {
        lines.insert(i, String::new());
        lines.insert(i, line.to_string());
    } else {
        return append(text, line);
    }
    join(&lines)
}

pub struct Outcome {
    pub file: PathBuf,
    pub added: bool,
}

pub fn brew(dir: &Path, kind: BrewKind, name: &str, note: Option<&str>, local: bool) -> Result<Outcome> {
    check_name(kind.word(), name)?;
    let file = brewfile(dir, local)?;
    let mut text = read(&file)?;
    if text.lines().any(|l| parse_brew_line(l) == Some((kind.word(), name))) {
        return Ok(Outcome { file, added: false });
    }
    if text.is_empty() && local {
        text = "# ~/.Brewfile.local — this machine only. Never committed.\n".into();
    }
    let line = with_note(&format!("{} \"{name}\"", kind.word()), note, 32);
    let new = if kind == BrewKind::Tap { insert_tap(&text, &line) } else { insert_in_section(&text, &line) };
    write_atomic(&file, &new)?;
    Ok(Outcome { file, added: true })
}

pub fn brew_install(kind: BrewKind, name: &str) -> Command {
    let mut c = Command::new("brew");
    match kind {
        BrewKind::Tap => c.args(["tap", name]),
        BrewKind::Brew => c.args(["install", name]),
        BrewKind::Cask => c.args(["install", "--cask", name]),
    };
    c
}

// ── uv / npm package lists ────────────────────────────────────────────────────

pub fn package(dir: &Path, list: &str, name: &str, note: Option<&str>) -> Result<Outcome> {
    check_name("package", name)?;
    let file = dir.join("packages").join(list);
    let text = read(&file)?;
    let present = text
        .lines()
        .filter(|l| !l.trim_start().starts_with('#'))
        .any(|l| l.split_whitespace().next() == Some(name));
    if present {
        return Ok(Outcome { file, added: false });
    }
    let mut lines = lines_of(&text);
    trim_trailing_blank(&mut lines);
    lines.push(with_note(name, note, 28));
    write_atomic(&file, &join(&lines))?;
    Ok(Outcome { file, added: true })
}

// ── zsh: aliases and functions ────────────────────────────────────────────────

/// Where a zsh snippet goes: the shared file, a tool module, or ~/.zshrc.local.
pub enum ZshTarget<'a> {
    Shared,
    Module(&'a str),
    Local,
}

fn zsh_file(dir: &Path, shared: &str, target: &ZshTarget) -> Result<PathBuf> {
    Ok(match target {
        ZshTarget::Shared => dir.join(ZSH).join(shared),
        ZshTarget::Local => home()?.join(".zshrc.local"),
        ZshTarget::Module(m) => {
            check_name("module", m)?;
            let f = dir.join(ZSH).join("modules").join(format!("{m}.zsh"));
            if !f.is_file() {
                bail!("no module {m}: create it with `rdots add module {m}`");
            }
            f
        }
    })
}

fn alias_name(line: &str) -> Option<&str> {
    let rest = line.trim_start().strip_prefix("alias ")?.trim_start();
    let rest = rest.strip_prefix("-- ").unwrap_or(rest);
    rest.split_once('=').map(|(n, _)| n.trim())
}

fn function_name(line: &str) -> Option<&str> {
    let l = line.trim_start();
    if let Some(rest) = l.strip_prefix("function ") {
        return rest.split(|c: char| c.is_whitespace() || c == '(' || c == '{').next();
    }
    let (name, rest) = l.split_once('(')?;
    let name = name.trim_end();
    (rest.trim_start().starts_with(')') && !name.is_empty() && !name.contains(char::is_whitespace)).then_some(name)
}

/// zsh single quotes cannot hold a `'`, so each one becomes `'\''`.
fn sh_quote(s: &str) -> String {
    format!("'{}'", s.replace('\'', r"'\''"))
}

fn every_zsh_file(dir: &Path) -> Vec<PathBuf> {
    let base = dir.join(ZSH);
    let mut files = vec![base.join("aliases.zsh"), base.join("functions.zsh")];
    files.extend(sorted_entries(&base.join("modules"), "zsh"));
    if let Ok(h) = home() {
        files.push(h.join(".zshrc.local"));
    }
    files
}

/// An alias or function name that already exists anywhere in the zsh config,
/// so `add` never creates a second, shadowing definition.
fn defined_in(dir: &Path, name: &str, pick: fn(&str) -> Option<&str>) -> Option<PathBuf> {
    every_zsh_file(dir)
        .into_iter()
        .find(|f| fs::read_to_string(f).is_ok_and(|t| t.lines().any(|l| pick(l) == Some(name))))
}

pub fn alias(dir: &Path, name: &str, cmd: &str, target: &ZshTarget) -> Result<Outcome> {
    check_name("alias", name)?;
    if name.contains('/') || name.contains('@') {
        bail!("invalid alias name {name:?}");
    }
    if let Some(file) = defined_in(dir, name, alias_name) {
        return Ok(Outcome { file, added: false });
    }
    let file = zsh_file(dir, "aliases.zsh", target)?;
    let line = format!("alias {name}={}", sh_quote(cmd));
    let text = read(&file)?;
    let new = match target {
        ZshTarget::Shared => insert_in_section(&text, &line),
        _ => append(&text, &line),
    };
    write_atomic(&file, &new)?;
    Ok(Outcome { file, added: true })
}

/// Adds an empty function and returns the line of its body, for the editor.
pub fn function(dir: &Path, name: &str, target: &ZshTarget) -> Result<(Outcome, usize)> {
    check_name("function", name)?;
    if name.contains('/') || name.contains('@') {
        bail!("invalid function name {name:?}");
    }
    if let Some(file) = defined_in(dir, name, function_name) {
        let line = read(&file)?.lines().position(|l| function_name(l) == Some(name)).unwrap_or(0) + 1;
        return Ok((Outcome { file, added: false }, line));
    }
    let file = zsh_file(dir, "functions.zsh", target)?;
    let block = format!("# {name} — what it does\n{name}() {{\n  # TODO\n}}");
    let text = read(&file)?;
    let new = match target {
        ZshTarget::Shared => insert_in_section(&text, &block),
        _ => append(&text, &block),
    };
    write_atomic(&file, &new)?;
    let line = new.lines().position(|l| function_name(l) == Some(name)).unwrap_or(0) + 2;
    Ok((Outcome { file, added: true }, line))
}

// ── Linking an existing file into the repo ────────────────────────────────────

/// Names that must never be moved into a git repo, even a private one.
fn looks_secret(name: &str) -> bool {
    let n = name.to_ascii_lowercase();
    n == ".env"
        || n.starts_with(".env.")
        || n == ".netrc"
        || n == ".pgpass"
        || n.starts_with("id_rsa")
        || n.starts_with("id_ed25519")
        || n.starts_with("id_ecdsa")
        || n.contains("credential")
        || n.contains("kubeconfig")
        || n.contains("secret")
        || [".pem", ".key", ".p12", ".pfx", ".local", ".zsh_history"].iter().any(|s| n.ends_with(s))
}

/// Relative path from directory `from` to `to`; both absolute and canonical.
fn relative(from: &Path, to: &Path) -> PathBuf {
    let f: Vec<_> = from.components().collect();
    let t: Vec<_> = to.components().collect();
    let common = f.iter().zip(&t).take_while(|(a, b)| a == b).count();
    let mut out = PathBuf::new();
    for _ in common..f.len() {
        out.push("..");
    }
    for c in &t[common..] {
        out.push(c);
    }
    out
}

/// Moves `~/<rel>` to `home/config/<rel>` and leaves a relative symlink in its
/// place: the same link stow makes, so the next `install.sh link` owns it.
/// Files only: stow runs with --no-folding and links leaves, not directories.
pub fn link(dir: &Path, path: &Path) -> Result<Outcome> {
    let home = fs::canonicalize(home()?)?;
    let meta = fs::symlink_metadata(path).with_context(|| format!("{} does not exist", pretty(path)))?;
    let parent = fs::canonicalize(path.parent().context("no parent directory")?)?;
    let name = path.file_name().context("path has no file name")?;
    let abs = parent.join(name);
    let rel = abs
        .strip_prefix(&home)
        .with_context(|| format!("{} is not under your home folder", pretty(&abs)))?
        .to_path_buf();
    let repo = fs::canonicalize(dir)?;
    let dest = repo.join("home/config").join(&rel);

    if meta.file_type().is_symlink() {
        if fs::canonicalize(&abs).is_ok_and(|t| t.starts_with(&repo)) {
            return Ok(Outcome { file: dest, added: false });
        }
        bail!("{} is a symlink to somewhere else; link its target instead", pretty(&abs));
    }
    if meta.is_dir() {
        bail!("{} is a folder; add the files inside it one at a time", pretty(&abs));
    }
    if looks_secret(&name.to_string_lossy()) {
        bail!("{} looks like a secret or machine-local file; it stays out of git", pretty(&abs));
    }
    if abs.starts_with(&repo) {
        bail!("{} is already inside the dotfiles repo", pretty(&abs));
    }
    for pkg in ["zsh", "git", "config"] {
        if repo.join("home").join(pkg).join(&rel).exists() {
            bail!("home/{pkg}/{} already exists in the repo", rel.display());
        }
    }

    fs::create_dir_all(dest.parent().context("no parent")?)?;
    fs::rename(&abs, &dest).with_context(|| format!("moving {} into the repo", pretty(&abs)))?;
    std::os::unix::fs::symlink(relative(&parent, &dest), &abs)?;
    Ok(Outcome { file: dest, added: true })
}

// ── list ──────────────────────────────────────────────────────────────────────

fn sorted_entries(dir: &Path, ext: &str) -> Vec<PathBuf> {
    let mut v: Vec<PathBuf> = fs::read_dir(dir)
        .into_iter()
        .flatten()
        .flatten()
        .map(|e| e.path())
        .filter(|p| p.extension().is_some_and(|e| e == ext))
        .collect();
    v.sort();
    v
}

fn walk(dir: &Path, out: &mut Vec<PathBuf>) {
    let Ok(rd) = fs::read_dir(dir) else { return };
    let mut entries: Vec<_> = rd.flatten().map(|e| e.path()).collect();
    entries.sort();
    for p in entries {
        if p.is_dir() && !p.is_symlink() {
            walk(&p, out);
        } else {
            out.push(p);
        }
    }
}

pub fn list(dir: &Path, kind: &str) -> Result<()> {
    use std::fmt::Write as _;
    let mut out = String::new();
    match kind {
        "brews" => {
            for file in [brewfile(dir, false)?, brewfile(dir, true)?] {
                for l in read(&file)?.lines() {
                    if let Some((k, n)) = parse_brew_line(l) {
                        writeln!(out, "{k:<5} {n:<40} {}", pretty(&file))?;
                    }
                }
            }
        }
        "aliases" | "functions" => {
            let pick: fn(&str) -> Option<&str> = if kind == "aliases" { alias_name } else { function_name };
            for file in every_zsh_file(dir) {
                for l in read(&file)?.lines() {
                    if let Some(n) = pick(l) {
                        writeln!(out, "{n:<24} {}", pretty(&file))?;
                    }
                }
            }
        }
        "modules" => {
            for m in sorted_entries(&dir.join(ZSH).join("modules"), "zsh") {
                writeln!(out, "{}", m.file_stem().unwrap_or_default().to_string_lossy())?;
            }
        }
        "links" => {
            let home = home()?;
            for pkg in ["zsh", "git", "config"] {
                let base = dir.join("home").join(pkg);
                let mut files = Vec::new();
                walk(&base, &mut files);
                for f in files {
                    let rel = f.strip_prefix(&base)?;
                    let target = home.join(rel);
                    let linked = fs::canonicalize(&target).ok() == fs::canonicalize(&f).ok();
                    writeln!(out, "{} ~/{}", if linked { "linked " } else { "MISSING" }, rel.display())?;
                }
            }
        }
        other => bail!("unknown list {other:?}"),
    }
    print_all(&out)
}

/// `rdots list | head` closes the pipe early; that is not an error.
pub fn print_all(text: &str) -> Result<()> {
    use std::io::Write as _;
    match std::io::stdout().lock().write_all(text.as_bytes()) {
        Err(e) if e.kind() == std::io::ErrorKind::BrokenPipe => Ok(()),
        r => Ok(r?),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn section_is_created_once_and_appended_to() {
        let a = insert_in_section("alias a='x'\n\n", "alias b='y'");
        assert_eq!(a, format!("alias a='x'\n\n{}\nalias b='y'\n", section_header()));
        let b = insert_in_section(&format!("{a}\n# ── Later ──\nalias z=1\n"), "alias c='z'");
        assert!(b.contains("alias b='y'\nalias c='z'\n\n# ── Later"));
    }

    #[test]
    fn taps_stay_with_taps() {
        let t = "# hdr\n\ntap \"a/b\"\n\nbrew \"jq\"\n";
        assert_eq!(insert_tap(t, "tap \"c/d\""), "# hdr\n\ntap \"a/b\"\ntap \"c/d\"\n\nbrew \"jq\"\n");
        assert_eq!(insert_tap("brew \"jq\"\n", "tap \"c/d\""), "tap \"c/d\"\n\nbrew \"jq\"\n");
    }

    #[test]
    fn parses_existing_definitions() {
        assert_eq!(parse_brew_line(r#"brew "starship"   # prompt"#), Some(("brew", "starship")));
        assert_eq!(alias_name("alias -- -='cd -'"), Some("-"));
        assert_eq!(alias_name("  alias ll='ls -l'"), Some("ll"));
        assert_eq!(function_name("mkcd() { mkdir -p \"$@\"; }"), Some("mkcd"));
        assert_eq!(function_name("function fcd {"), Some("fcd"));
        assert_eq!(function_name("echo (x)"), None);
    }

    #[test]
    fn quotes_and_pads() {
        assert_eq!(sh_quote("it's"), r"'it'\''s'");
        assert_eq!(with_note("brew \"jq\"", Some("json"), 32), format!("{:<32}# json", "brew \"jq\""));
        assert_eq!(relative(Path::new("/h/.config/x"), Path::new("/h/r/home/config/.config/x/f")), PathBuf::from("../../r/home/config/.config/x/f"));
    }

    #[test]
    fn secrets_are_refused() {
        assert!(looks_secret(".env.prod") && looks_secret("id_ed25519") && looks_secret(".zshrc.local"));
        assert!(!looks_secret("config.toml"));
    }
}
