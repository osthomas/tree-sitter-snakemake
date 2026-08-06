#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCAL_ROOT="$ROOT/.nvim-local"

# Everything under runtime/ and xdg/ is regenerable: build.sh recompiles the
# parsers, copies the queries/config/theme, and recreates the directory
# layout.  runtime/pack (downloaded plugins) is not referenced by the local
# config, so it is removed along with the rest.
rm -rf "$LOCAL_ROOT/runtime"
rm -rf "$LOCAL_ROOT/xdg"
