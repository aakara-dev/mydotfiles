//! Git-style plugins: `rdots foo args…` runs `<repo>/scripts/rdots-foo.sh`.
//! New features can ship as a bash script committed to the dotfiles repo,
//! with no rdots release.

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

const PREFIX: &str = "rdots-";

pub fn script(dir: &Path, name: &str) -> Option<PathBuf> {
    if name.is_empty() || !name.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_') {
        return None;
    }
    let p = dir.join("scripts").join(format!("{PREFIX}{name}.sh"));
    p.is_file().then_some(p)
}

/// Plugin names with the first comment line after the shebang as summary.
pub fn list(dir: &Path) -> Vec<(String, String)> {
    let mut out: Vec<(String, String)> = fs::read_dir(dir.join("scripts"))
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let file = e.file_name().to_string_lossy().into_owned();
            let name = file.strip_prefix(PREFIX)?.strip_suffix(".sh")?.to_string();
            let text = fs::read_to_string(e.path()).unwrap_or_default();
            let about = text
                .lines()
                .filter(|l| !l.starts_with("#!"))
                .find_map(|l| l.strip_prefix('#').map(|s| s.trim().to_string()))
                .unwrap_or_default();
            Some((name, about))
        })
        .collect();
    out.sort();
    out
}

pub fn help_text(dir: &Path) -> Option<String> {
    let plugins = list(dir);
    if plugins.is_empty() {
        return None;
    }
    let mut s = String::from("Plugins (scripts/rdots-<name>.sh in the dotfiles repo):\n");
    for (n, a) in plugins {
        s.push_str(&format!("  {n:<12} {a}\n"));
    }
    Some(s)
}

pub fn command(dir: &Path, script: &Path, args: &[std::ffi::OsString]) -> Command {
    let mut c = Command::new("bash");
    c.arg(script).args(args).env("DOTFILES", dir);
    c
}
