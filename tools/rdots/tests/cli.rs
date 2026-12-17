//! Runs the real binary against a throwaway $HOME and a fake dotfiles repo
//! whose install.sh only echoes its arguments. Nothing is installed.

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Output, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};

static N: AtomicUsize = AtomicUsize::new(0);

struct Env {
    root: PathBuf,
}

impl Env {
    fn new() -> Self {
        let root = std::env::temp_dir()
            .join(format!("rdots-test-{}-{}", std::process::id(), N.fetch_add(1, Ordering::SeqCst)));
        let _ = fs::remove_dir_all(&root);
        fs::create_dir_all(root.join("home")).unwrap();
        let root = fs::canonicalize(root).unwrap();
        Env { root }
    }

    fn home(&self) -> PathBuf {
        self.root.join("home")
    }

    /// A minimal checkout with the files rdots edits.
    fn repo(&self, at: &Path) -> PathBuf {
        let w = |p: &str, s: &str| {
            let f = at.join(p);
            fs::create_dir_all(f.parent().unwrap()).unwrap();
            fs::write(f, s).unwrap();
        };
        w("install.sh", "echo \"install.sh $*\"\nexit ${FAKE_EXIT:-0}\n");
        w("scripts/doctor.sh", "echo \"doctor $*\"\n");
        w("scripts/rdots-hello.sh", "#!/usr/bin/env bash\n# Say hello\necho \"hello $* from $DOTFILES\"\n");
        w("Brewfile", "# Brewfile\n\ntap \"a/b\"\n\n# ── Shell ──\nbrew \"jq\"\n");
        w("packages/uv-tools.txt", "# uv tools\nruff                        # lint\n");
        w("home/zsh/.config/zsh/aliases.zsh", "# ── Nav ──\nalias ..='cd ..'\n");
        w("home/zsh/.config/zsh/functions.zsh", "mkcd() { mkdir -p \"$1\"; }\n");
        w("home/zsh/.config/zsh/modules/git.zsh", "# git\n");
        at.to_path_buf()
    }

    fn cmd(&self, args: &[&str]) -> Command {
        let mut c = Command::new(env!("CARGO_BIN_EXE_rdots"));
        c.args(args)
            .env("HOME", self.home())
            .env_remove("DOTFILES")
            .env_remove("VISUAL")
            .env("EDITOR", "true")
            .current_dir(&self.root);
        c
    }

    fn run(&self, args: &[&str]) -> Output {
        self.cmd(args).output().unwrap()
    }
}

impl Drop for Env {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.root);
    }
}

fn stdout(o: &Output) -> String {
    String::from_utf8_lossy(&o.stdout).into_owned()
}

fn stderr(o: &Output) -> String {
    String::from_utf8_lossy(&o.stderr).into_owned()
}

/// A configured env: repo at ~/dots, recorded in ~/.dotfiles-path.
fn configured() -> (Env, PathBuf) {
    let e = Env::new();
    let repo = e.repo(&e.home().join("dots"));
    fs::write(e.home().join(".dotfiles-path"), format!("{}\n", repo.display())).unwrap();
    (e, repo)
}

#[test]
fn version() {
    let e = Env::new();
    let o = e.run(&["--version"]);
    assert_eq!(stdout(&o).trim(), format!("rdots {}", env!("CARGO_PKG_VERSION")));
}

#[test]
fn unconfigured_says_run_init() {
    let e = Env::new();
    let o = e.run(&["doctor"]);
    assert!(!o.status.success());
    assert!(stderr(&o).contains("rdots init"), "{}", stderr(&o));
}

#[test]
fn resolution_order_and_bad_source_is_an_error() {
    let (e, repo) = configured();
    assert_eq!(stdout(&e.run(&["path"])).trim(), repo.display().to_string());

    let other = e.repo(&e.root.join("other"));
    let o = e.cmd(&["path"]).env("DOTFILES", &other).output().unwrap();
    assert_eq!(stdout(&o).trim(), other.display().to_string());

    let o = e.cmd(&["path", "--dir", "~/dots"]).env("DOTFILES", &other).output().unwrap();
    assert_eq!(stdout(&o).trim(), repo.display().to_string());

    let o = e.cmd(&["path"]).env("DOTFILES", e.root.join("nope")).output().unwrap();
    assert!(!o.status.success());
    assert!(stderr(&o).contains("$DOTFILES"), "{}", stderr(&o));
}

#[test]
fn steps_pass_args_and_exit_codes_through() {
    let (e, _) = configured();
    assert_eq!(stdout(&e.run(&["check"])).trim(), "install.sh --check");
    assert_eq!(stdout(&e.run(&["link"])).trim(), "install.sh link");
    let o = e.cmd(&["doctor"]).env("FAKE_EXIT", "3").output().unwrap();
    assert_eq!(o.status.code(), Some(3));
}

#[test]
fn init_prompts_clones_and_records() {
    let e = Env::new();
    let src = e.repo(&e.root.join("src"));
    let git = |args: &[&str]| {
        let ok = Command::new("git").arg("-C").arg(&src).args(args).output().unwrap().status.success();
        assert!(ok, "git {args:?}");
    };
    git(&["init", "-q"]);
    git(&["add", "-A"]);
    git(&["-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qm", "init"]);

    let mut child = e
        .cmd(&["init", "--repo", src.to_str().unwrap()])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    child.stdin.take().unwrap().write_all(b"~/.mydots\n").unwrap();
    let o = child.wait_with_output().unwrap();
    assert!(o.status.success(), "{}{}", stdout(&o), stderr(&o));
    assert!(stdout(&o).contains("Install dotfiles into [~/.mydotfiles]"));
    assert!(stdout(&o).contains("install.sh --check"));

    let target = e.home().join(".mydots");
    assert!(target.join("install.sh").is_file());
    let recorded = fs::read_to_string(e.home().join(".dotfiles-path")).unwrap();
    assert_eq!(recorded.trim(), target.display().to_string());

    // Second run adopts the checkout instead of cloning again.
    let o = e.run(&["init", "--dir", "~/.mydots"]);
    assert!(stdout(&o).contains("Using the existing checkout"), "{}", stdout(&o));

    // A non-empty unrelated folder is refused.
    fs::create_dir_all(e.home().join("junk")).unwrap();
    fs::write(e.home().join("junk/f"), "x").unwrap();
    let o = e.run(&["init", "--dir", "~/junk"]);
    assert!(!o.status.success());
}

#[test]
fn add_brew_cask_tap_is_idempotent() {
    let (e, repo) = configured();
    for args in [
        ["add", "brew", "ripgrep", "-m", "search", "--no-install"].as_slice(),
        &["add", "brew", "ripgrep", "--no-install"],
        &["add", "cask", "ghostty", "--no-install"],
        &["add", "tap", "c/d", "--no-install"],
        &["add", "brew", "jq", "--no-install"],
    ] {
        let o = e.run(args);
        assert!(o.status.success(), "{args:?}: {}", stderr(&o));
    }
    let b = fs::read_to_string(repo.join("Brewfile")).unwrap();
    assert_eq!(b.matches("\"ripgrep\"").count(), 1);
    assert_eq!(b.matches("\"jq\"").count(), 1);
    assert!(b.contains("tap \"a/b\"\ntap \"c/d\"\n"), "{b}");
    assert!(b.contains("# ── Added by rdots"));
    assert!(b.contains(&format!("{:<32}# search", "brew \"ripgrep\"")), "{b}");
    assert!(b.contains("cask \"ghostty\""));
}

#[test]
fn add_local_brew_goes_to_brewfile_local() {
    let (e, repo) = configured();
    assert!(e.run(&["add", "cask", "slack", "--local", "--no-install"]).status.success());
    let local = fs::read_to_string(e.home().join(".Brewfile.local")).unwrap();
    assert!(local.contains("cask \"slack\""));
    assert!(!fs::read_to_string(repo.join("Brewfile")).unwrap().contains("slack"));
}

#[test]
fn add_uv_and_rejects_local() {
    let (e, repo) = configured();
    assert!(e.run(&["add", "uv", "sqlfluff", "--no-install"]).status.success());
    assert!(e.run(&["add", "uv", "ruff", "--no-install"]).status.success());
    let t = fs::read_to_string(repo.join("packages/uv-tools.txt")).unwrap();
    assert_eq!(t, "# uv tools\nruff                        # lint\nsqlfluff\n");
    assert!(!e.run(&["add", "uv", "x", "--local", "--no-install"]).status.success());
}

#[test]
fn add_alias_targets_and_dedupes() {
    let (e, repo) = configured();
    let zsh = repo.join("home/zsh/.config/zsh");
    assert!(e.run(&["add", "alias", "gs", "git status -sb"]).status.success());
    assert!(e.run(&["add", "alias", "gs", "something else"]).status.success());
    assert!(e.run(&["add", "alias", "q", "echo 'hi'"]).status.success());
    let a = fs::read_to_string(zsh.join("aliases.zsh")).unwrap();
    assert_eq!(a.matches("alias gs=").count(), 1);
    assert!(a.contains("alias gs='git status -sb'\nalias q='echo '\\''hi'\\'''\n"), "{a}");

    assert!(e.run(&["add", "alias", "gl", "git log", "--module", "git"]).status.success());
    assert!(fs::read_to_string(zsh.join("modules/git.zsh")).unwrap().contains("alias gl='git log'"));
    assert!(!e.run(&["add", "alias", "x", "y", "--module", "nope"]).status.success());

    assert!(e.run(&["add", "alias", "work", "cd ~/w", "--local"]).status.success());
    assert!(fs::read_to_string(e.home().join(".zshrc.local")).unwrap().contains("alias work='cd ~/w'"));
}

#[test]
fn add_function_stub_and_existing() {
    let (e, repo) = configured();
    let f = repo.join("home/zsh/.config/zsh/functions.zsh");
    assert!(e.run(&["add", "function", "hello"]).status.success());
    let t = fs::read_to_string(&f).unwrap();
    assert!(t.contains("hello() {\n  # TODO\n}\n"), "{t}");
    let o = e.run(&["add", "function", "mkcd"]);
    assert!(stdout(&o).contains("already in"), "{}", stdout(&o));
}

#[test]
fn add_link_moves_and_symlinks_relatively() {
    let (e, repo) = configured();
    let cfg = e.home().join(".config/tool/config.toml");
    fs::create_dir_all(cfg.parent().unwrap()).unwrap();
    fs::write(&cfg, "k = 1\n").unwrap();

    let o = e.run(&["add", "link", "~/.config/tool/config.toml", "--no-install"]);
    assert!(o.status.success(), "{}", stderr(&o));
    let dest = repo.join("home/config/.config/tool/config.toml");
    assert_eq!(fs::read_to_string(&dest).unwrap(), "k = 1\n");
    let target = fs::read_link(&cfg).unwrap();
    assert!(target.is_relative(), "{}", target.display());
    assert_eq!(fs::read_to_string(&cfg).unwrap(), "k = 1\n");

    let o = e.run(&["add", "link", "~/.config/tool/config.toml", "--no-install"]);
    assert!(stdout(&o).contains("already in"), "{}", stdout(&o));

    fs::write(e.home().join(".env"), "TOKEN=x\n").unwrap();
    assert!(!e.run(&["add", "link", "~/.env", "--no-install"]).status.success());
    assert!(e.home().join(".env").is_file());
}

#[test]
fn plugins_run_and_show_in_help() {
    let (e, repo) = configured();
    let o = e.run(&["hello", "a", "b"]);
    assert_eq!(stdout(&o).trim(), format!("hello a b from {}", repo.display()));
    assert!(stdout(&e.run(&["--help"])).contains("hello        Say hello"));
    let o = e.run(&["nosuch"]);
    assert!(!o.status.success());
    assert!(stderr(&o).contains("rdots-nosuch.sh"));
}
