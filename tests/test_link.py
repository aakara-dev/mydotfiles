"""scripts/link.sh against a throwaway $HOME: linking, backups, dry runs, unlink, pruning."""

import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]
LINK = REPO / "scripts" / "link.sh"
STOW = shutil.which("stow")
FILETREE = REPO / "tools/filetree/htmltree.py"

pytestmark = pytest.mark.skipif(STOW is None, reason="stow not installed")


def run(home: Path, *args: str, agents: str = "claude") -> subprocess.CompletedProcess:
    # System dirs first, so no installed claude/cursor CLI leaks into detection;
    # stow's own dir last. DOTFILES_AGENTS pins which agents count as installed.
    env = {
        "HOME": str(home),
        "PATH": f"/usr/bin:/bin:/usr/sbin:/sbin:{Path(STOW).parent}",
        "DOTFILES_AGENTS": agents,
        "LANG": os.environ.get("LANG", "C.UTF-8"),
    }
    return subprocess.run(
        ["bash", str(LINK), *args],
        env=env,
        capture_output=True,
        text=True,
        stdin=subprocess.DEVNULL,
        timeout=120,
        check=False,
    )


def target(p: Path) -> Path:
    return p.resolve(strict=True)


def snapshot(root: Path) -> dict[str, str]:
    out = {}
    for p in sorted(root.rglob("*")):
        rel = str(p.relative_to(root))
        if p.is_symlink():
            out[rel] = "-> " + os.readlink(p)
        elif p.is_file():
            out[rel] = p.read_text(errors="replace")
        else:
            out[rel] = "<dir>"
    return out


@pytest.fixture
def home(tmp_path: Path) -> Path:
    h = tmp_path / "home"
    h.mkdir()
    return h


def test_fresh_link_claude_only(home: Path) -> None:
    r = run(home)
    assert r.returncode == 0, r.stderr
    assert target(home / ".zshrc") == REPO / "home/zsh/.zshrc"
    assert target(home / ".gitconfig") == REPO / "home/git/.gitconfig"
    assert target(home / ".claude/CLAUDE.md") == REPO / "agents/AGENTS.md"
    assert (
        target(home / ".claude/settings.json") == REPO / "agents/claude/settings.json"
    )
    for skill in (REPO / "agents/skills").iterdir():
        assert target(home / ".claude/skills" / skill.name) == skill
    assert (
        target(home / ".claude/hooks/guard-shell.py")
        == REPO / "agents/hooks/guard-shell.py"
    )
    assert not (home / ".cursor").exists()
    assert target(home / ".local/bin/filetree") == FILETREE
    for seeded in (".zshrc.local", ".gitconfig.local", ".gitconfig-work.local"):
        assert (home / seeded).is_file() and not (home / seeded).is_symlink()
    assert (home / ".dotfiles-path").read_text().strip() == str(REPO)


def test_real_file_is_backed_up(home: Path) -> None:
    (home / ".gitconfig").write_text("[user]\n  name = mine\n")
    assert run(home).returncode == 0
    backups = list(home.glob(".gitconfig.bak.*"))
    assert len(backups) == 1
    assert backups[0].read_text() == "[user]\n  name = mine\n"
    assert target(home / ".gitconfig") == REPO / "home/git/.gitconfig"


def test_simulate_changes_nothing(home: Path) -> None:
    (home / ".gitconfig").write_text("mine\n")
    (home / ".claude").mkdir()
    before = snapshot(home)
    r = run(home, "--simulate", agents="claude cursor")
    assert r.returncode == 0, r.stdout + r.stderr
    assert "would back up" in r.stdout
    assert snapshot(home) == before


def test_second_run_is_a_noop(home: Path) -> None:
    assert run(home).returncode == 0
    before = snapshot(home)
    r = run(home)
    assert r.returncode == 0, r.stderr
    assert "backed up" not in r.stdout
    assert not list(home.glob("**/*.bak.*"))
    assert snapshot(home) == before


def test_stale_link_replaced_and_its_target_untouched(
    home: Path, tmp_path: Path
) -> None:
    old = tmp_path / "old-dotfiles" / "zshrc"
    old.parent.mkdir()
    old.write_text("old\n")
    (home / ".zshrc").symlink_to(old)
    assert run(home).returncode == 0
    assert target(home / ".zshrc") == REPO / "home/zsh/.zshrc"
    assert old.read_text() == "old\n"


def test_cursor_rules_rendered_and_user_rules_kept(home: Path) -> None:
    rules = home / ".cursor/rules"
    rules.mkdir(parents=True)
    (rules / "my-own.mdc").write_text("mine\n")
    assert run(home, agents="cursor").returncode == 0

    core = (rules / "00-agents.mdc").read_text()
    assert "alwaysApply: true" in core
    assert (REPO / "agents/AGENTS.md").read_text() in core

    py = (rules / "skill-python.mdc").read_text()
    assert 'globs: "**/*.py,**/pyproject.toml"' in py
    assert "alwaysApply: false" in py
    assert "\nname: python" not in py  # front matter stripped, body kept
    assert "## Logging" in py

    assert (rules / "my-own.mdc").read_text() == "mine\n"
    assert target(home / ".cursor/hooks.json") == REPO / "agents/cursor/hooks.json"
    assert target(home / ".cursor/skills/python") == REPO / "agents/skills/python"
    assert not (home / ".claude").exists()


def test_unlink_removes_only_what_it_created(home: Path) -> None:
    assert run(home, agents="claude cursor").returncode == 0
    mine = home / ".claude/skills/synced"
    mine.mkdir()
    (mine / "keep.txt").write_text("keep\n")
    (home / ".cursor/rules/my-own.mdc").write_text("mine\n")

    r = run(home, "--unlink", agents="claude cursor")
    assert r.returncode == 0, r.stderr

    into_repo = [
        p
        for p in home.rglob("*")
        if p.is_symlink() and str(REPO) in os.path.realpath(p)
    ]
    assert into_repo == []
    assert not (home / ".local/bin/filetree").is_symlink()
    assert not list((home / ".cursor/rules").glob("skill-*.mdc"))
    assert not (home / ".cursor/rules/00-agents.mdc").exists()
    assert (mine / "keep.txt").read_text() == "keep\n"
    assert (home / ".cursor/rules/my-own.mdc").read_text() == "mine\n"
    assert (home / ".zshrc.local").is_file()


def test_prunes_only_dangling_links_into_the_repo(home: Path) -> None:
    (home / ".cursor/rules").mkdir(parents=True)
    (home / ".config/zsh/profile.d").mkdir(parents=True)
    (home / ".config/keep").mkdir(parents=True)
    legacy = home / ".cursor/rules/azure.mdc"
    legacy.symlink_to(REPO / "work/cursor/.cursor/rules/azure.mdc")
    relative = home / ".cursor/identity.json"
    relative.symlink_to(f"../{REPO.name}/work/cursor/.cursor/identity.json")
    (home / ".config/zsh/profile.d/10-old.zsh").symlink_to(REPO / "work/zsh/10-old.zsh")
    (home / ".config/zsh/profile.d/99-mine.zsh").write_text("mine\n")
    elsewhere = home / ".config/keep/dangling"
    elsewhere.symlink_to("/nonexistent/elsewhere")
    (home / ".gitconfig-profile").symlink_to(home / ".gitconfig-work")

    r = run(home)
    assert r.returncode == 0, r.stderr
    assert "Pruned" in r.stdout
    for gone in (
        legacy,
        relative,
        home / ".config/zsh/profile.d/10-old.zsh",
        home / ".gitconfig-profile",
    ):
        assert not gone.is_symlink(), gone
    assert elsewhere.is_symlink()
    assert (home / ".config/zsh/profile.d/99-mine.zsh").read_text() == "mine\n"


def test_no_agents_links_home_only(home: Path) -> None:
    r = run(home, agents="none")
    assert r.returncode == 0, r.stderr
    assert "agent pack not linked" in r.stdout
    assert target(home / ".zshrc") == REPO / "home/zsh/.zshrc"
    assert target(home / ".local/bin/filetree") == FILETREE
    assert not (home / ".claude").exists()
    assert not (home / ".cursor").exists()
