# tree-sitter-snakemake

[![CI](https://github.com/osthomas/tree-sitter-snakemake/workflows/CI/badge.svg)](https://github.com/osthomas/tree-sitter-snakemake/actions)

A tree-sitter grammar for
[Snakemake](https://snakemake.readthedocs.io/en/stable/),
a workflow management system.

Snakemake is an extension of Python, and tree-sitter-snakemake is an extension
of [tree-sitter-python](https://github.com/tree-sitter/tree-sitter-python).

## Branch Structure

In this repository, the `main` branch is the editor-ready branch, kept up-to-date automatically from `build`.

- **`main`**: contains the generated parser (`src/parser.c`), language bindings (`bindings/`), and final query files (`queries/`), ready for editor plugins and package managers to consume.
  Build tooling is available under `build_tools/` for reference, but **`pixi run build` should not be run on `main`**, since the structural files are already present.

- **`build`**: the development branch.
  Grammar sources, build tooling, and CI workflows live here.
  On every push to `build`, GitHub Actions regenerates the tree-sitter outputs and opens or updates a PR against `main`.

To contribute to the grammar, work on the `build` branch.

<!-- build-branch-only -->

## Development

[pixi](https://pixi.sh) is used to manage the development environment (Node.js, tree-sitter-cli, Python).

```bash
pixi run clean          # remove generated files
pixi run build          # generate src/parser.c, bindings/, queries/, etc.
pixi run tests          # run all tests (tree-sitter + pytest)
pixi run clean-tests    # clean, regenerate, and test from scratch
```

Files under version control (e.g. `src/scanner.c`, `pyproject.toml`) will not be overwritten by `pixi run build`.

To update the `tree-sitter-python` dependency:
```bash
pixi run --environment build npm install tree-sitter-python@latest
# or update all dependencies
pixi run --environment build npm install
```

## Syncing with Snakemake

Directive keywords and highlight keyword lists are kept in separate JSON files, so most synchronization work can be done by editing them only, without touching the grammar or query source files.

- `directives.json`: source of truth for grammar-level directive names and statement groupings. Read directly by `grammar.js`.
- `highlights.json`: source of truth for highlight keyword lists (builtin objects, job parameter objects, helper functions, classes). Used to generate `queries/snakemake/highlights.scm` from `build_tools/queries/highlights.template.scm`.
- `build_tools/queries/update_highlights.cjs`: combines the hand-written query template with the directive and highlight JSON data, and writes the editor-ready `queries/snakemake/highlights.scm`.

When Snakemake adds, removes, or renames directives, update these JSON data files to reflect the changes, then run `pixi run build` or `pixi run clean-tests` to apply them.

> **Warning**: `queries/snakemake/injections.scm` is **hand-written**, not generated. It routes strings to the `snakemake_iostr` / `snakemake_shell` sub-grammars via an explicit whitelist of directive names, and is the one query file with non-obvious special cases. If you touch string handling, read the document in its header first.
