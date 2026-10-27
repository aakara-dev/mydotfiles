---
name: file-header
description: Add or repair standard @File/@Date/@Author/@MailTo/@Project headers in existing files. Use when asked to fix or backfill headers; new files get them automatically from a hook.
---

# File header (bulk / repair)

New files are handled by the `ensure-file-header` hook — don't hand-write headers for them.
For existing files, run the same library the hook uses so output is identical:

```bash
python3 -I - <<'PY' path/to/file1.py path/to/file2.sh
import os, sys
from pathlib import Path
sys.path.insert(0, str(Path(os.environ.get("DOTFILES", "~/.mydotfiles")).expanduser() / "agents" / "lib"))
from headers import apply_header
for f in sys.argv[1:]:
    print(f, "->", apply_header(Path(f).resolve()) or "unchanged")
PY
```

- Identity: `git config user.name/email` inside the repo (includeIf picks personal/work),
  overridden by `<repo>/.agent-identity.json`.
- It skips files that already have `@File`, K8s manifests starting with `apiVersion:`,
  markdown, JSON, lockfiles and vendored dirs; keeps an existing shebang; merges an existing
  Python module docstring into the header.
- Only refresh `@Date` on an existing header when explicitly asked.
