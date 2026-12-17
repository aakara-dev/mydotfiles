//! rdots: install and customise the dotfiles checkout from any directory.
//!
//! The binary is only the front end. Config lives as plain files in the git
//! checkout the user chose at `rdots init`, and installing is still done by
//! the repo's own `install.sh` and `scripts/*.sh`, so a brew upgrade of rdots
//! never changes the config and a config change never needs a release.

mod add;
mod plugins;
mod repo;

use std::ffi::OsString;
use std::io::{self, BufRead, Write};
use std::os::unix::process::ExitStatusExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::{Context, Result, bail};
use clap::{CommandFactory, FromArgMatches, Parser, Subcommand, ValueEnum};

use add::{BrewKind, ZshTarget};

#[derive(Parser)]
#[command(name = "rdots", version, about, allow_external_subcommands = true)]
struct Cli {
    /// Dotfiles checkout to use (default: $DOTFILES, then ~/.dotfiles-path)
    #[arg(long, global = true, value_name = "PATH")]
    dir: Option<PathBuf>,
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Clone (or adopt) the dotfiles into a folder you choose, then dry-run
    Init {
        /// Git URL to clone
        #[arg(long, default_value = repo::DEFAULT_REPO)]
        repo: String,
    },
    /// Full install: packages, symlinks, macOS defaults
    Install,
    /// Dry run: report what install would change
    Check,
    /// Packages only (Brewfile, ~/.Brewfile.local, uv and npm tools)
    Bootstrap,
    /// Symlinks only
    Link,
    /// macOS defaults only
    Macos,
    /// Apply the MCP manifest to Claude Code
    Mcp,
    /// Health check
    Doctor,
    /// git pull --ff-only, then relink
    Update,
    /// git status and a quiet health check
    Status,
    /// Open the repo (or a file in it) in $EDITOR
    Edit { file: Option<PathBuf> },
    /// Print the checkout path: cd "$(rdots path)"
    Path,
    /// Add a package, alias, function, module, skill or linked file
    Add {
        #[command(subcommand)]
        what: AddCmd,
    },
    /// List what the dotfiles manage
    List {
        #[arg(value_enum, default_value = "brews")]
        kind: ListKind,
    },
    /// Commit every change in the repo (never pushes)
    Save {
        #[arg(short, long)]
        message: Option<String>,
    },
    #[command(external_subcommand)]
    Plugin(Vec<OsString>),
}

#[derive(Subcommand)]
enum AddCmd {
    /// Homebrew formula, into the Brewfile
    Brew(Pkg),
    /// Homebrew cask, into the Brewfile
    Cask(Pkg),
    /// Homebrew tap, next to the other taps
    Tap(Pkg),
    /// Python CLI, into packages/uv-tools.txt
    Uv(Pkg),
    /// Global npm CLI, into packages/npm-tools.txt
    Npm(Pkg),
    /// Shell alias, into aliases.zsh (or a module, or ~/.zshrc.local)
    Alias {
        name: String,
        command: String,
        #[command(flatten)]
        to: Where,
    },
    /// Shell function stub, opened in $EDITOR
    Function {
        name: String,
        #[command(flatten)]
        to: Where,
    },
    /// zsh module for one tool (scripts/new-module.sh)
    Module { tool: String },
    /// Agent skill (scripts/new-skill.sh)
    Skill { name: String },
    /// Move a file from your home folder into the repo and symlink it back
    Link {
        path: String,
        /// Do not run `install.sh link` afterwards
        #[arg(long)]
        no_install: bool,
    },
}

#[derive(clap::Args)]
struct Pkg {
    name: String,
    /// Comment written next to the entry
    #[arg(short = 'm', long = "note")]
    note: Option<String>,
    /// This machine only (~/.Brewfile.local); Homebrew entries only
    #[arg(long)]
    local: bool,
    /// Only edit the file; do not install
    #[arg(long)]
    no_install: bool,
}

#[derive(clap::Args)]
struct Where {
    /// Put it in modules/<MODULE>.zsh
    #[arg(long, conflicts_with = "local")]
    module: Option<String>,
    /// This machine only: ~/.zshrc.local
    #[arg(long)]
    local: bool,
}

impl Where {
    fn target(&self) -> ZshTarget<'_> {
        match (&self.module, self.local) {
            (Some(m), _) => ZshTarget::Module(m),
            (None, true) => ZshTarget::Local,
            (None, false) => ZshTarget::Shared,
        }
    }
}

#[derive(Clone, Copy, ValueEnum)]
enum ListKind {
    Brews,
    Aliases,
    Functions,
    Modules,
    Links,
    Plugins,
}

// ── Running child processes ───────────────────────────────────────────────────

/// Runs with inherited stdio and returns the exit code to pass through.
pub fn run(mut c: Command) -> Result<i32> {
    let prog = c.get_program().to_string_lossy().into_owned();
    let st = c.status().with_context(|| format!("running {prog}"))?;
    Ok(st.code().unwrap_or_else(|| 128 + st.signal().unwrap_or(1)))
}

pub fn install_sh(dir: &Path, args: &[&str]) -> Command {
    let mut c = Command::new("bash");
    c.arg(dir.join("install.sh")).args(args).current_dir(dir);
    c
}

fn git(dir: &Path, args: &[&str]) -> Command {
    let mut c = Command::new("git");
    c.arg("-C").arg(dir).args(args);
    c
}

/// `$EDITOR` may carry flags ("code -w"); falls back to nvim, then vi.
fn editor() -> Vec<String> {
    let from_env = std::env::var("VISUAL").ok().or_else(|| std::env::var("EDITOR").ok());
    if let Some(e) = from_env.filter(|e| !e.trim().is_empty()) {
        return e.split_whitespace().map(String::from).collect();
    }
    let has = |p: &str| Command::new("sh").args(["-c", &format!("command -v {p}")]).output().is_ok_and(|o| o.status.success());
    vec![if has("nvim") { "nvim" } else { "vi" }.to_string()]
}

fn open_editor(cwd: &Path, file: &Path, line: Option<usize>) -> Result<i32> {
    let mut argv = editor();
    let prog = argv.remove(0);
    let mut c = Command::new(&prog);
    c.args(argv).current_dir(cwd);
    let base = Path::new(&prog).file_name().unwrap_or_default().to_string_lossy().into_owned();
    if let Some(n) = line
        && ["vi", "vim", "nvim", "nano", "hx", "emacs", "micro", "kak"].contains(&base.as_str())
    {
        c.arg(format!("+{n}"));
    }
    c.arg(file);
    run(c)
}

fn prompt(q: &str) -> Result<String> {
    print!("{q}");
    io::stdout().flush()?;
    let mut s = String::new();
    io::stdin().lock().read_line(&mut s)?;
    Ok(s.trim().to_string())
}

/// Reports an edit and, when it was inside the repo, the diff it produced.
fn report(dir: &Path, what: &str, out: &add::Outcome) -> Result<()> {
    if out.added {
        println!("added {what} → {}", repo::pretty(&out.file));
        let repo = std::fs::canonicalize(dir)?;
        if std::fs::canonicalize(&out.file).is_ok_and(|f| f.starts_with(&repo)) {
            run(git(dir, &["diff", "--stat"]))?;
        }
    } else {
        println!("{what} already in {}; nothing changed", repo::pretty(&out.file));
    }
    Ok(())
}

// ── Commands ──────────────────────────────────────────────────────────────────

fn add_package(dir: &Path, kind: BrewKind, p: &Pkg) -> Result<i32> {
    let out = add::brew(dir, kind, &p.name, p.note.as_deref(), p.local)?;
    report(dir, &format!("{} {}", kind_word(kind), p.name), &out)?;
    if p.no_install { Ok(0) } else { run(add::brew_install(kind, &p.name)) }
}

fn kind_word(k: BrewKind) -> &'static str {
    match k {
        BrewKind::Tap => "tap",
        BrewKind::Brew => "brew",
        BrewKind::Cask => "cask",
    }
}

fn add_list_pkg(dir: &Path, list: &str, p: &Pkg, install: &[&str]) -> Result<i32> {
    if p.local {
        bail!("--local is only for Homebrew entries; {list} is shared by every machine");
    }
    let out = add::package(dir, list, &p.name, p.note.as_deref())?;
    report(dir, &p.name, &out)?;
    if p.no_install {
        return Ok(0);
    }
    let mut c = Command::new(install[0]);
    c.args(&install[1..]).arg(&p.name);
    run(c)
}

fn add(dir: &Path, what: AddCmd) -> Result<i32> {
    match what {
        AddCmd::Brew(p) => add_package(dir, BrewKind::Brew, &p),
        AddCmd::Cask(p) => add_package(dir, BrewKind::Cask, &p),
        AddCmd::Tap(p) => add_package(dir, BrewKind::Tap, &p),
        AddCmd::Uv(p) => add_list_pkg(dir, "uv-tools.txt", &p, &["uv", "tool", "install"]),
        AddCmd::Npm(p) => add_list_pkg(dir, "npm-tools.txt", &p, &["pnpm", "add", "-g"]),
        AddCmd::Alias { name, command, to } => {
            let out = add::alias(dir, &name, &command, &to.target())?;
            report(dir, &format!("alias {name}"), &out)?;
            if out.added {
                println!("reload the shell to use it: exec zsh");
            }
            Ok(0)
        }
        AddCmd::Function { name, to } => {
            let (out, line) = add::function(dir, &name, &to.target())?;
            report(dir, &format!("function {name}"), &out)?;
            open_editor(dir, &out.file, Some(line))
        }
        AddCmd::Module { tool } => {
            let mut c = Command::new("bash");
            c.arg(dir.join("scripts/new-module.sh")).arg(tool);
            run(c)
        }
        AddCmd::Skill { name } => {
            let mut c = Command::new("bash");
            c.arg(dir.join("scripts/new-skill.sh")).arg(name);
            run(c)
        }
        AddCmd::Link { path, no_install } => {
            let out = add::link(dir, &repo::expand(&path)?)?;
            report(dir, &path, &out)?;
            if out.added && !no_install { run(install_sh(dir, &["link"])) } else { Ok(0) }
        }
    }
}

fn save(dir: &Path, message: Option<String>) -> Result<i32> {
    let code = run(git(dir, &["add", "-A"]))?;
    if code != 0 {
        return Ok(code);
    }
    if git(dir, &["diff", "--cached", "--quiet"]).status()?.success() {
        println!("nothing to commit");
        return Ok(0);
    }
    run(git(dir, &["status", "--short"]))?;
    let msg = match message {
        Some(m) => m,
        None => prompt("Commit message: ")?,
    };
    if msg.is_empty() {
        bail!("empty commit message; changes are staged but not committed");
    }
    run(git(dir, &["commit", "-m", &msg]))
}

fn dispatch(cli: Cli) -> Result<i32> {
    if let Cmd::Init { repo } = &cli.cmd {
        return repo::init(cli.dir.as_deref(), Some(repo));
    }
    let dir = repo::resolve(cli.dir.as_deref())?;
    let step = |s: &str| run(install_sh(&dir, &[s]));
    match cli.cmd {
        Cmd::Init { .. } => unreachable!("handled above"),
        Cmd::Install => run(install_sh(&dir, &[])),
        Cmd::Check => step("--check"),
        Cmd::Bootstrap => step("bootstrap"),
        Cmd::Link => step("link"),
        Cmd::Macos => step("macos"),
        Cmd::Mcp => step("mcp"),
        Cmd::Doctor => step("doctor"),
        Cmd::Update => {
            let code = run(git(&dir, &["pull", "--ff-only"]))?;
            if code != 0 { Ok(code) } else { step("link") }
        }
        Cmd::Status => {
            let code = run(git(&dir, &["status", "-sb"]))?;
            let mut c = Command::new("bash");
            c.arg(dir.join("scripts/doctor.sh")).arg("--quiet");
            Ok(code.max(run(c)?))
        }
        Cmd::Edit { file } => open_editor(&dir, &file.unwrap_or_else(|| PathBuf::from(".")), None),
        Cmd::Path => {
            println!("{}", dir.display());
            Ok(0)
        }
        Cmd::Add { what } => add(&dir, what),
        Cmd::List { kind: ListKind::Plugins } => {
            let text: String = plugins::list(&dir).iter().map(|(n, a)| format!("{n:<12} {a}\n")).collect();
            add::print_all(&text)?;
            Ok(0)
        }
        Cmd::List { kind } => {
            let k = kind.to_possible_value().expect("no skipped variants");
            add::list(&dir, k.get_name())?;
            Ok(0)
        }
        Cmd::Save { message } => save(&dir, message),
        Cmd::Plugin(argv) => {
            let name = argv[0].to_string_lossy();
            match plugins::script(&dir, &name) {
                Some(s) => run(plugins::command(&dir, &s, &argv[1..])),
                None => bail!("unknown command {name:?}: no scripts/rdots-{name}.sh in {} (see rdots --help)", repo::pretty(&dir)),
            }
        }
    }
}

fn main() {
    // Plugins are listed in --help, so peek at the checkout before parsing.
    // Errors here are ignored: --help must work before `rdots init`.
    let mut cmd = Cli::command();
    if let Some(text) = repo::resolve(None).ok().and_then(|d| plugins::help_text(&d)) {
        cmd = cmd.after_help(text);
    }
    let cli = Cli::from_arg_matches(&cmd.get_matches()).unwrap_or_else(|e| e.exit());
    match dispatch(cli) {
        Ok(code) => std::process::exit(code),
        Err(e) => {
            eprintln!("rdots: {e:#}");
            std::process::exit(1);
        }
    }
}
