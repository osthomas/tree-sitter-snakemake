#!/usr/bin/env bash
set -euo pipefail

# Build the project-local Neovim runtime from the artifacts already produced by `pixi run build`,
# compiles the parser shared libraries and copies queries/config/theme into `.nvim-local`.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
if [ ! -f "$ROOT/src/parser.c" ]; then
  echo "Missing src/parser.c — run 'pixi run build' first." >&2
  exit 1
fi

LOCAL_ROOT="$ROOT/.nvim-local"
RUNTIME_DIR="$LOCAL_ROOT/runtime"  # Copied queries and colorscheme into
CONFIG_DIR="$LOCAL_ROOT/xdg/config/nvim"  # Copied config into
PARSER_DIR="$LOCAL_ROOT/xdg/data/nvim/site/parser"  # Built parsers into

mkdir -p "$RUNTIME_DIR/queries/snakemake"
mkdir -p "$RUNTIME_DIR/queries/snakemake_iostr"
mkdir -p "$RUNTIME_DIR/queries/snakemake_message"
mkdir -p "$RUNTIME_DIR/queries/snakemake_shell"
mkdir -p "$RUNTIME_DIR/queries/python"
mkdir -p "$RUNTIME_DIR/colors"
mkdir -p "$CONFIG_DIR"
mkdir -p "$PARSER_DIR"

# Compile the project parsers from the generated C sources.
cc -O2 -fPIC -Isrc                  -shared src/parser.c src/scanner.c   -o "$PARSER_DIR/snakemake.so"
cc -O2 -fPIC -Isnakemake_iostr/src  -shared snakemake_iostr/src/parser.c -o "$PARSER_DIR/snakemake_iostr.so"
cc -O2 -fPIC -Isnakemake_message/src -shared snakemake_message/src/parser.c -o "$PARSER_DIR/snakemake_message.so"
cc -O2 -fPIC -Isnakemake_shell/src  -shared snakemake_shell/src/parser.c snakemake_shell/src/scanner.c -o "$PARSER_DIR/snakemake_shell.so"

# nvim needs the python parser and highlight query for run-block content to be highlighted.
PYTHON_SRC="$ROOT/node_modules/tree-sitter-python"
if [ -d "$PYTHON_SRC/src" ]; then
  cc -O2 -fPIC -I"$PYTHON_SRC/src" \
    -shared "$PYTHON_SRC/src/parser.c" "$PYTHON_SRC/src/scanner.c" \
    -o "$PARSER_DIR/python.so"
  cp "$PYTHON_SRC/queries/highlights.scm" "$RUNTIME_DIR/queries/python/"
  cp "$PYTHON_SRC/queries/tags.scm" "$RUNTIME_DIR/queries/python/" 2>/dev/null || true
fi

# Copy the project queries (checked-in and generated) into the runtime.
cp queries/snakemake/*.scm "$RUNTIME_DIR/queries/snakemake/"
cp snakemake_iostr/queries/*.scm "$RUNTIME_DIR/queries/snakemake_iostr/"
cp snakemake_message/queries/*.scm "$RUNTIME_DIR/queries/snakemake_message/"
cp snakemake_shell/queries/*.scm "$RUNTIME_DIR/queries/snakemake_shell/"

# Copy the config and colorscheme sources.
cp .nvim-local/bin/xdg/init.lua "$CONFIG_DIR/init.lua"
cp .nvim-local/bin/xdg/colors/snakemake-dark.lua "$RUNTIME_DIR/colors/"
