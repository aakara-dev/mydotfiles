---
name: file-header
description: >-
  Add or fix standard file headers (@File, @Date, @Author, @MailTo, @Project) for
  Python, shell, Scala, SQL, YAML, JS/TS, Dockerfile, and Terraform. Use when the
  user asks for headers, missing headers, or to regenerate file metadata headers.
---

# File header

## Field resolution

1. Project `.cursor/identity.json`
2. `~/.cursor/identity.json`
3. `git config user.name` / `user.email`
4. Defaults: `Rajnish.Kumar` / `rajnish.kumar@iqvia.com`

- `@File` = basename of target
- `@Date` = now with `date_format` (default `%b %d, %H:%M:%S`)
- `@Project` = identity `project` or git root basename or cwd basename

## Templates

Read from `~/.cursor/templates/headers/`:

| Kind | Template |
|------|----------|
| Python | `python.py.tmpl` |
| Shell | `shell.sh.tmpl` |
| Scala | `scala.scala.tmpl` |
| SQL | `sql.sql.tmpl` |
| YAML | `yaml.yaml.tmpl` |
| JS/TS | `javascript.js.tmpl` |
| Dockerfile | `dockerfile.tmpl` |
| Terraform | `terraform.tf.tmpl` |

Replace `{{FILE}}`, `{{DATE}}`, `{{AUTHOR}}`, `{{EMAIL}}`, `{{PROJECT}}`.

## Rules

- If a header with `@File` already exists, leave it unless user asks to refresh `@Date` only.
- Skip: `.md`, lockfiles, JSON data, binaries, `node_modules`, `.venv`, K8s YAML starting with `apiVersion:`.
- Prefer running/relying on the `ensure-file-header` hook for new agent-created files; use this skill for bulk/manual fixes.

## Python example

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   load_eas_kz_dist_m.py
@Date           :   Aug 06, 11:56:56
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   lion
"""
```
