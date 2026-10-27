# docs.zsh — documentation generation (mkdocs, quarto, pandoc, marp, diagrams)

# ── MkDocs (Material) ─────────────────────────────────────────────────────────
if command -v mkdocs &>/dev/null; then
  alias mkd='mkdocs serve'
  alias mkdb='mkdocs build --strict'
  alias mkdg='mkdocs gh-deploy'
fi

# ── Quarto — notebooks, reports, dashboards ───────────────────────────────────
if command -v quarto &>/dev/null; then
  alias qp='quarto preview'
  alias qr='quarto render'
fi

# ── Slides from Markdown ──────────────────────────────────────────────────────
command -v marp &>/dev/null   && alias slides-build='marp --html'
command -v slides &>/dev/null && alias slides-run='slides'

# ── Pandoc conversions ────────────────────────────────────────────────────────
if command -v pandoc &>/dev/null; then
  md2pdf()  { pandoc "${1:?input.md}" -o "${1:r}.pdf" --pdf-engine=weasyprint 2>/dev/null \
              || pandoc "$1" -o "${1:r}.pdf"; }
  md2docx() { pandoc "${1:?input.md}" -o "${1:r}.docx"; }
  # Confluence storage format — paste directly into a Confluence page source.
  md2conf() { pandoc "${1:?input.md}" -f markdown -t html --wrap=none; }
fi

# ── Infrastructure docs ───────────────────────────────────────────────────────
if command -v terraform-docs &>/dev/null; then
  # Regenerate the README table for a Terraform module in place.
  tfdocs() { terraform-docs markdown table --output-file README.md --output-mode inject "${1:-.}"; }
fi
command -v helm-docs &>/dev/null && alias helmdocs='helm-docs --chart-search-root=.'

# ── Diagrams ──────────────────────────────────────────────────────────────────
if command -v mmdc &>/dev/null; then
  # mmd diagram.mmd → diagram.svg
  mmd() { mmdc -i "${1:?input.mmd}" -o "${1:r}.svg" -b transparent; }
fi
command -v dot &>/dev/null && { dotsvg() { dot -Tsvg "${1:?input.dot}" -o "${1:r}.svg"; }; }

# ── Markdown preview in the terminal ──────────────────────────────────────────
command -v glow &>/dev/null && alias md='glow -p'
