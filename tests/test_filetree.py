"""tools/filetree/htmltree.py smoke test: renders a tree and keeps secrets off the page."""

import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
SCRIPT = REPO / "tools" / "filetree" / "htmltree.py"


def test_renders_tree_and_skips_env(tmp_path: Path) -> None:
    proj = tmp_path / "proj"
    (proj / "src").mkdir(parents=True)
    (proj / "src" / "app.py").write_text('"""Entry point for the demo app."""\n')
    (proj / "README.md").write_text("# proj\n\nA demo project.\n")
    (proj / ".env").write_text("TOKEN=<REDACTED>\n")
    (proj / ".env.example").write_text("TOKEN=\n")
    out = tmp_path / "tree.html"

    # Plain interpreter, not the uv shebang: the script is stdlib-only.
    r = subprocess.run(
        [sys.executable, "-I", str(SCRIPT), str(proj), "-o", str(out), "--offline"],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert r.returncode == 0, r.stderr
    page = out.read_text()
    assert "app.py" in page
    assert "Entry point for the demo app." in page
    assert ".env.example" in page
    assert '[".env",' not in page  # file entries are ["<name>", "<role>", "<desc>"]
    assert "<REDACTED>" not in page
