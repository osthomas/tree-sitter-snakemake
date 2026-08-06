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

> **Warning**: `queries/snakemake/injections.scm` is **hand-written**, not generated. It routes strings to the `snakemake_iostr` / `snakemake_shell` sub-grammars via an explicit whitelist of directive names and magic function calls, and is the one query file with non-obvious special cases. If you touch string handling, read the document in its header first.

## Design of sub-grammars

Snakemake strings carry a special syntax: braces enclose variable names that either form filename patterns (e.g. `input`/`output` blocks) or get filled in at runtime (`shell` blocks).
Highlighting that syntax while editing a Snakefile is valuable, but parsing it *inside* the main grammar would be a hazard:
Snakemake is dynamic Python, and strings that build themselves (via concatenation `'a{' + (x := 'b}')` or calls `(lambda x: x+'}')('{x')`) cannot be decoded statically.
Handling such extremes inside the scanner would risk breaking the parser.

So string-internal highlighting lives entirely in the query layer and stays **out of the grammar and scanner**:
`queries/snakemake/injections.scm` recognizes the surrounding context (a directive or a magic function) and injects a dedicated sub-grammar over the `string_content` range at highlight time.

This decoupling:

1. lets editors (e.g. nvim) correctly track every element inside a string;
2. guarantees sub-grammar concerns never affect the outer analysis, so the same infrastructure stays valid as a unified grammar that all snakemake-adjacent tools can build on;
3. enables richer lexical highlighting, such as the format fields inside shell commands and potential capability of bash highlighting;
4. keeps the distinct syntaxes separate: Snakemake syntax, wildcard strings, shell strings, and the contexts that select them;
5. keeps context detection flexible: magic functions like `touch()` / `shell()` are recognized and rendered without touching the grammar.

Because the sub-grammars are applied only when an editor's highlight engine re-parses a matched range, the parser knows nothing about them;
`grammar.js` remains the sole source of the parse tree, so every string stays a plain `string_content` node with no sub-grammar structure.
API consumers (i.e. the Python binding) read no query files, so their result is independent of `injections.scm` / `highlights.scm` and unaffected by any sub-grammar details.
