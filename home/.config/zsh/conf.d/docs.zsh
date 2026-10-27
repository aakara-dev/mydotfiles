# docs.zsh — docs bundle helpers (pandoc, glow, terraform-docs, helm-docs, mermaid).

if (( $+commands[pandoc] )); then
  md2docx() { pandoc "${1:?input.md}" -o "${1:r}.docx"; }
  # Confluence storage format — paste into a Confluence page source.
  md2conf() { pandoc "${1:?input.md}" -f markdown -t html --wrap=none; }
fi

# Regenerate a Terraform module README table in place.
(( $+commands[terraform-docs] )) && tfdocs() { terraform-docs markdown table --output-file README.md --output-mode inject "${1:-.}"; }
(( $+commands[helm-docs] )) && alias helmdocs='helm-docs --chart-search-root=.'
(( $+commands[mmdc] )) && mmd() { mmdc -i "${1:?input.mmd}" -o "${1:r}.svg" -b transparent; }
(( $+commands[glow] )) && alias md='glow -p'
