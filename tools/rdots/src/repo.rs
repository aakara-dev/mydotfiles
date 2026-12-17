//! Finding the dotfiles checkout, and `rdots init` which creates it.
//!
//! The checkout location is recorded in `~/.dotfiles-path`, the same file
//! `scripts/link.sh` writes and `.zshrc` reads, so the shell's `$DOTFILES` and
//! rdots always agree on where the repo lives.

use std::fs;
use std::io::{self, BufRead, Write};
use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::{Context, Result, bail};

pub const DEFAULT_REPO: &str = "https://github.com/aakara-dev/rdots.git";
const DEFAULT_DIR: &str = "~/.mydotfiles";

pub fn home() -> Result<PathBuf> {
    dirs::home_dir().context("cannot determine the home directory ($HOME is unset)")
}

fn path_file() -> Result<PathBuf> {
    Ok(home()?.join(".dotfiles-path"))
}

/// `~` and `~/x` expand to $HOME; relative paths are taken from the cwd.
pub fn expand(p: &str) -> Result<PathBuf> {
    let p = p.trim();
    let path = if p == "~" {
        home()?
    } else if let Some(rest) = p.strip_prefix("~/") {
        home()?.join(rest)
    } else {
        PathBuf::from(p)
    };
    Ok(if path.is_absolute() { path } else { std::env::current_dir()?.join(path) })
}

/// Shows a path with $HOME as `~`, for messages.
pub fn pretty(p: &Path) -> String {
    match home().ok().and_then(|h| p.strip_prefix(&h).ok().map(Path::to_path_buf)) {
        Some(rel) if rel.as_os_str().is_empty() => "~".into(),
        Some(rel) => format!("~/{}", rel.display()),
        None => p.display().to_string(),
    }
}

fn is_checkout(dir: &Path) -> bool {
    dir.join("install.sh").is_file()
}

/// The first source that is set wins: `--dir`, then `$DOTFILES`, then
/// `~/.dotfiles-path`. A source that is set but wrong is an error rather than
/// a silent fall-through, so a typo never edits a different checkout.
pub fn resolve(flag: Option<&Path>) -> Result<PathBuf> {
    let (dir, source) = if let Some(d) = flag {
        (expand(&d.to_string_lossy())?, "--dir")
    } else if let Some(d) = std::env::var_os("DOTFILES").filter(|v| !v.is_empty()) {
        (expand(&d.to_string_lossy())?, "$DOTFILES")
    } else if let Ok(s) = fs::read_to_string(path_file()?) {
        (expand(s.trim())?, "~/.dotfiles-path")
    } else {
        bail!("no dotfiles checkout configured: run `rdots init`");
    };
    if !is_checkout(&dir) {
        bail!(
            "{} (from {source}) is not a dotfiles checkout (no install.sh): run `rdots init`",
            pretty(&dir)
        );
    }
    Ok(dir)
}

fn prompt_dir(default: &str) -> Result<String> {
    print!("Install dotfiles into [{default}]: ");
    io::stdout().flush()?;
    let mut line = String::new();
    io::stdin().lock().read_line(&mut line)?;
    let line = line.trim();
    Ok(if line.is_empty() { default.to_string() } else { line.to_string() })
}

/// Clones (or adopts) the checkout and records where it is. Never installs:
/// it ends with the read-only `install.sh --check` so the user sees what
/// `rdots install` would change first.
pub fn init(flag: Option<&Path>, repo: Option<&str>) -> Result<i32> {
    let default = fs::read_to_string(path_file()?)
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| DEFAULT_DIR.to_string());
    let answer = match flag {
        Some(d) => d.to_string_lossy().into_owned(),
        None => prompt_dir(&default)?,
    };
    let dir = expand(&answer)?;

    if is_checkout(&dir) {
        println!("Using the existing checkout at {}", pretty(&dir));
    } else if dir.exists() && fs::read_dir(&dir)?.next().is_some() {
        bail!(
            "{} exists and is not a dotfiles checkout; pick an empty or new folder",
            pretty(&dir)
        );
    } else {
        let url = repo.unwrap_or(DEFAULT_REPO);
        println!("Cloning {url} into {}", pretty(&dir));
        let ok = Command::new("git")
            .arg("clone")
            .arg(url)
            .arg(&dir)
            .status()
            .context("running git (install the Xcode Command Line Tools: xcode-select --install)")?
            .success();
        if !ok || !is_checkout(&dir) {
            bail!("clone failed or {url} is not a dotfiles repo (no install.sh)");
        }
    }

    fs::write(path_file()?, format!("{}\n", dir.display()))?;
    println!("Recorded {} in ~/.dotfiles-path\n", pretty(&dir));

    let code = crate::run(crate::install_sh(&dir, &["--check"]))?;
    println!("\nNext: `rdots install` (packages, symlinks, macOS defaults), then `exec zsh`.");
    Ok(code)
}
