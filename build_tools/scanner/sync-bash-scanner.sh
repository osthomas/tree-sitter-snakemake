#!/usr/bin/env bash
set -euo pipefail

# Generate snakemake_shell/src/scanner.c from the tree-sitter-bash scanner.
# The scanner is used verbatim; the only change is the external-scanner symbol
# prefix (tree_sitter_bash_* -> tree_sitter_snakemake_shell_*), which the
# generated parser.c references by the grammar's name.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

bash_scanner="node_modules/tree-sitter-bash/src/scanner.c"
shell_scanner="snakemake_shell/src/scanner.c"

if [ ! -f "$bash_scanner" ]; then
    echo "tree-sitter-bash scanner not found, run npm-install first" >&2
    exit 1
fi

mkdir -p "$(dirname "$shell_scanner")"
cp "$bash_scanner" "$shell_scanner"
sed -i 's/tree_sitter_bash_external_scanner_/tree_sitter_snakemake_shell_external_scanner_/g' "$shell_scanner"
