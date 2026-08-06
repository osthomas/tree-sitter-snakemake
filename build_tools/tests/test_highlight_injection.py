#!/usr/bin/env python3
"""
Highlight injection snapshot test.

Verifies that the snakemake_iostr grammar is correctly injected into
string_content nodes by the snakemake grammar, producing the expected
highlight captures.

Uses `tree-sitter highlight --html` with a custom theme that assigns
unique colors to each capture type.  This code path is identical to what
editors (Neovim, Helix) use.

Why not `tree-sitter test` assertions?
---------------------------------------
`tree-sitter test` has a latent out-of-bounds bug when highlight assertions
cover captures that originate from an injected sub-grammar.  The relevant line
in crates/cli/src/test_highlight.rs (v0.26.8):

    let highlight_name = &highlight_names[(highlight.2).0];  // line 171

`highlight_names` is built exclusively from the *primary* grammar's capture
table.  Each grammar in a multi-grammar injection compiles its captures into a
*global* index space shared across all grammars; injected captures receive
indices that continue after the primary grammar's range.  `tree-sitter test`
never merges the injected grammar's captures into `highlight_names`, so those
higher indices are out of bounds.

Concrete example (observed with tree-sitter-cli v0.26.8):

    thread 'main' panicked at crates/cli/src/test_highlight.rs:171:39:
    index out of bounds: the len is 9 but the index is 9

The panic is silently data-dependent: it only fires when a capture from the
injected grammar receives a global index >= len(highlight_names).  Whether
that happens depends on how many captures the primary grammar explicitly
declares.  For example, `@label` from the injected grammar may share an index
already claimed by the primary (no panic), while `@variable.parameter.builtin`
gets a fresh index beyond the primary's range (panic).

Current state (build branch):  queries/snakemake/highlights.scm explicitly
declares `@variable` and `@function.builtin`, making the primary capture table
large enough that all snakemake_iostr indices currently fall within bounds.
`tree-sitter test` therefore does not panic *today* — but this is a fragile
coincidence: adding a new capture to snakemake_iostr or removing one from the
primary grammar could silently reintroduce the panic.

Fix required upstream: either bounds-check line 171, or unify capture-index
tables across injection boundaries before running highlight assertions.
No upstream issue exists for this specific case as of 2026-05.

This Python test uses `tree-sitter highlight --html` instead, which calls the
`tree-sitter-highlight` Rust crate.  That crate correctly unifies capture
indices across injection boundaries — the same code path used by editors
(Neovim, Helix) — and is unaffected by the bug above.

Test Usage:
  pixi run test-html

Or, after `pixi run npm-install && pixi run build`:
  PATH="$PWD/.pixi/envs/dev/bin:$PATH" pytest build_tools/tests/test_highlight_injection.py

This test shells out to `tree-sitter highlight --html`. Running pytest outside
Pixi must therefore use an environment where the tree-sitter CLI is on PATH.
"""

import re
from pathlib import Path
from html.parser import HTMLParser
from tempfile import NamedTemporaryFile
import subprocess
import json

COLOR_TO_CAPTURE = {
    "#aa0000": "variable",
    "#bb0000": "variable.builtin",
    "#cc0000": "variable.parameter.builtin",
    "#dd0000": "variable.member",
    "#00aa00": "label",
    "#0000aa": "string.escape",
    "#007700": "string",
    "#aa00aa": "keyword",
    "#00aaaa": "type",
    "#ee4400": "punctuation.delimiter",
    "#4400ee": "punctuation.bracket",
}
COLOR_TO_THEME = {"theme": {v: {"color": k} for k, v in COLOR_TO_CAPTURE.items()}}


class HighlightHTMLParser(HTMLParser):
    """Extract (text, capture_name) tuples from tree-sitter HTML output."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.parts: list[tuple[str, str]] = []
        self._capture_stack = [""]
        self._in_body = False
        self._in_table = False
        self._in_line_cell = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]):
        attr_map = dict(attrs)

        if tag == "body":
            self._in_body = True
            return
        if tag == "table" and self._in_body:
            self._in_table = True
            return
        if tag == "td" and self._in_table:
            self._in_line_cell = attr_map.get("class") == "line"
            return
        if tag == "span" and self._in_line_cell:
            style = attr_map.get("style", "") or ""
            self._capture_stack.append(self._capture_from_style(style))

    def handle_endtag(self, tag: str):
        if tag == "span" and self._in_line_cell and len(self._capture_stack) > 1:
            self._capture_stack.pop()
            return
        if tag == "td" and self._in_table:
            self._in_line_cell = False
            return
        if tag == "table":
            self._in_table = False
            return
        if tag == "body":
            self._in_body = False

    def handle_data(self, data: str):
        if self._in_line_cell and data:
            self.parts.append((data, self._capture_stack[-1]))

    def _capture_from_style(self, style: str):
        color = re.search(r"#[0-9a-fA-F]{6}", style)
        if not color:
            return ""
        return color.group().lower()


def get_highlights(snakecode: str):
    """Return ordered (text, capture_name_or_empty) tuples from highlighted HTML."""
    repo_root = Path(__file__).resolve().parent.parent.parent
    # --config-path replaces the whole tree-sitter config, so parser-directories
    # must be included here (the default ~/.config/tree-sitter/config.json is not
    # merged).  node_modules is a container of tree-sitter-* grammar dirs, which is
    # how the injected bash grammar is registered for the CLI.
    with (
        NamedTemporaryFile("w", suffix=".json", delete=False) as tmptheme,
        NamedTemporaryFile("w", suffix=".smk", delete=False) as tmpsmk,
    ):
        tmpsmk.write(snakecode)
        tmpsmk.flush()
        tmptheme.write(
            json.dumps(
                {
                    **COLOR_TO_THEME,
                    "parser-directories": [str(repo_root / "node_modules")],
                }
            )
        )
        tmptheme.flush()
        result = subprocess.run(
            [
                "tree-sitter",
                "highlight",
                "--html",
                "--config-path",
                str(tmptheme.name),
                str(tmpsmk.name),
            ],
            capture_output=True,
            text=True,
        )
    assert result.returncode == 0, f"tree-sitter highlight failed: {result.stderr}"

    html_parser = HighlightHTMLParser()
    html_parser.feed(result.stdout)
    html_parser.close()
    return [(s, COLOR_TO_CAPTURE.get(l, "")) for s, l in html_parser.parts]


def test_rule_and_directives():
    example = (
        "rule ruleA:\n"
        "    # comment\n"
        '    input: a = "b",\n'
        '        b = "c",\n'
        '        c = "{sample}.txt",\n'
        '    output: "{sample}.tsv",\n'
        "# comment\n"
        "        # comment\n"
        '        d = "d"\n'
        "    shell:\n"
        "#   ^^^^^ label\n"
        '        "cat {input:q} > {output.d:q}"\n'
        '        f"{input:d}"\n'
        '        "{input}"\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("ruleA", "type"), (":\n", "")),
        ("    # comment\n", ""),
        *(("    ", ""), ("input", "label"), (': a = "', "")),
        *(("b", "string"), ('",\n', "")),
        *(('        b = "', ""), ("c", "string"), ('",\n', "")),
        # keyword-argument value: injected into iostr, wildcard recognized
        *(
            ('        c = "', ""),
            ("{", "string"),
            ("sample", "variable"),
            ("}", "string"),
            (".txt", "string"),
            ('",\n', ""),
        ),
        *(("    ", ""), ("output", "label"), (': "', "")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".tsv", "string")),
        *(('",\n', ""), ("# comment\n", "")),
        *(("        # comment\n", ""), ('        d = "', "")),
        *(("d", "string"), ('"\n', "")),
        # shell: snakemake_shell embeds bash; format fields keep their
        # structure (command words / braces render as plain string)
        *(("    ", ""), ("shell", "label"), (":\n", "")),
        ("#   ^^^^^ label\n", ""),
        *(('        "', ""), ("cat {", "string")),
        *(("input", "label"), (":", "string")),
        ("q", "variable.parameter.builtin"),
        ("} > {", "string"),
        *(("output", "label"), (".", "punctuation.delimiter")),
        ("d", "variable.member"),
        *((":", "string"), ("q", "variable.parameter.builtin")),
        *(("}", "string"), ('"\n', "")),
        # f-string is not a plain shell string: no snakemake_shell injection,
        # and the f-string interpolation is not a block-context job-param label
        ('        f"{input:d}"\n', ""),
        *(
            ('        "', ""),
            ("{", "string"),
            ("input", "label"),
            ("}", "string"),
            ('"\n', ""),
        ),
    ]


def test_wildcards():
    example = (
        "rule wildcard_highlights:\n"
        '    input: "{sample}.txt"\n'
        '    output: "{sample}.tsv"\n'
        "    shell:\n"
        '        "cat {input:q} > {output}"\n'
        '        "{input.a} {output.b}"\n'
        '        "{{escaped}}"\n'
        '        f"{input:q}"\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("wildcard_highlights", "type"), (":\n", "")),
        *(("    ", ""), ("input", "label")),
        *((': "', ""), ("{", "string")),
        *(("sample", "variable"), ("}", "string"), (".txt", "string")),
        ('"\n', ""),
        *(("    ", ""), ("output", "label")),
        *((': "', ""), ("{", "string")),
        *(("sample", "variable"), ("}", "string"), (".tsv", "string")),
        ('"\n', ""),
        *(("    ", ""), ("shell", "label"), (":\n", "")),
        *(('        "', ""), ("cat {", "string")),
        *(("input", "label"), (":", "string")),
        ("q", "variable.parameter.builtin"),
        ("} > {", "string"),
        *(("output", "label"), ("}", "string"), ('"\n', "")),
        *(('        "', ""), ("{", "string"), ("input", "label")),
        *((".", "punctuation.delimiter"), ("a", "variable.member")),
        ("} {", "string"),
        *(("output", "label"), (".", "punctuation.delimiter")),
        *(("b", "variable.member"), ("}", "string"), ('"\n', "")),
        # escaped braces render as string (the `}}` escape spills onto the word)
        *(('        "', ""), ("{{", "string"), ("escaped}}", "string.escape")),
        ('"\n', ""),
        ('        f"{input:q}"\n', ""),
    ]


def test_routing_whitelist_shell_and_message():
    # shell: and message: use Python's str.format (format_wildcards), but
    # message: is prose (snakemake_message: format fields only) while shell:
    # embeds bash (snakemake_shell).
    example = (
        "rule r:\n"
        '    input: a = "{sample}.txt"\n'
        '    message: "converting {input[0]} via {params.p:q}"\n'
        '    shell: "cat {input[0]} > {output.d:q}"\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        # input: keyword-argument value -> iostr, wildcard (no subscript support)
        *(("    ", ""), ("input", "label"), (': a = "', "")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".txt", "string")),
        ('"\n', ""),
        # message: -> snakemake_message (format fields only, no bash)
        *(("    ", ""), ("message", "label"), (': "', "")),
        *(("converting ", "string"), ("{", "string")),
        *(("input", "label"), ("[", "punctuation.bracket")),
        ("0", "label"),
        *(
            ("]", "punctuation.bracket"),
            ("}", "string"),
            (" via ", "string"),
            ("{", "string"),
        ),
        *(("params", "label"), (".", "punctuation.delimiter")),
        ("p", "variable.member"),
        *((":", "string"), ("q", "variable.parameter.builtin"), ("}", "string")),
        ('"\n', ""),
        # shell: -> snakemake_shell (bash embedded; command words/braces are
        # plain string in this theme, format fields keep their structure)
        *(("    ", ""), ("shell", "label"), (': "', "")),
        *(("cat {", "string"), ("input", "label")),
        *(("[", "punctuation.bracket"), ("0", "label"), ("]", "punctuation.bracket")),
        ("} > {", "string"),
        *(("output", "label"), (".", "punctuation.delimiter")),
        ("d", "variable.member"),
        *((":", "string"), ("q", "variable.parameter.builtin"), ("}", "string")),
        ('"\n', ""),
    ]


def test_routing_whitelist_script_iostr():
    # script:/notebook: paths use `utils.format` (str.format semantics restricted
    # to wildcards/params), so they get snakemake_message: {params.scriptname} is
    # a format field with attribute access (no bash).
    example = (
        "rule r:\n"
        '    output: "{sample}.out"\n'
        '    script: "scripts/{params.scriptname}.py"\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        *(("    ", ""), ("output", "label"), (': "', "")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".out", "string")),
        ('"\n', ""),
        # script: -> snakemake_message; {params.scriptname} is a format field
        *(("    ", ""), ("script", "label"), (': "', "")),
        *(("scripts/", "string"), ("{", "string")),
        *(("params", "label"), (".", "punctuation.delimiter")),
        ("scriptname", "variable.member"),
        *(("}", "string"), (".py", "string"), ('"\n', "")),
    ]


def test_use_rule_inheritance_highlights():
    assert get_highlights("use rule a as b with:\n") == [
        ("use", "keyword"),
        (" ", ""),
        ("rule", "keyword"),
        (" ", ""),
        ("a", "type"),
        (" ", ""),
        ("as", "keyword"),
        (" ", ""),
        ("b", "type"),
        (" ", ""),
        ("with", "keyword"),
        (":\n", ""),
    ]


def test_use_rule_import_highlights():
    assert get_highlights("use rule a from mod as b with:\n") == [
        ("use", "keyword"),
        (" ", ""),
        ("rule", "keyword"),
        (" ", ""),
        ("a", "type"),
        (" ", ""),
        ("from", "keyword"),
        (" ", ""),
        ("mod", "type"),
        (" ", ""),
        ("as", "keyword"),
        (" ", ""),
        ("b", "type"),
        (" ", ""),
        ("with", "keyword"),
        (":\n", ""),
    ]


def test_routing_function_calls_iostr():
    # The first positional string argument of the iostr magic functions is a
    # path/pattern expanded with apply_wildcards -> snakemake_iostr, so the
    # wildcard name is a variable (identifier-only grammar).
    example = (
        "rule r:\n"
        '    input: temp("out/{sample}.txt"), ancient("ref.fa"), '
        'glob_wildcards("reads/{sample}.fq")\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        *(("    ", ""), ("input", "label")),
        *((': temp("', ""), ("out/", "string")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".txt", "string")),
        *(('"), ancient("', ""), ("ref.fa", "string")),
        *(('"), glob_wildcards("', ""), ("reads/", "string")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".fq", "string")),
        ('")\n', ""),
    ]


def test_routing_function_call_shell():
    # `shell("...")` in a run block executes a command expanded with
    # format_wildcards -> snakemake_shell (bash embedded), so {input}/{output}
    # are labels; command words/braces are plain string in this theme.
    example = "rule r:\n" "    run:\n" '        shell("cat {input} > {output}")\n'
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        *(("    ", ""), ("run", "label"), (":\n", "")),
        *(('        shell("', ""), ("cat {", "string")),
        *(("input", "label"), ("} > {", "string")),
        *(("output", "label"), ("}", "string")),
        ('")\n', ""),
    ]


def test_routing_function_call_only_first_string():
    # The `.` anchor restricts the match to the first string of the argument
    # list: the second argument of temp() is not a path pattern.
    example = (
        "rule r:\n" '    input: temp("out/{sample}.txt", "ignored {not_a_wildcard}")\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        *(("    ", ""), ("input", "label")),
        *((': temp("', ""), ("out/", "string")),
        *(("{", "string"), ("sample", "variable"), ("}", "string"), (".txt", "string")),
        # second string: not injected, stays a plain string from the main grammar
        *(('", "', ""), ("ignored {not_a_wildcard}", "string"), ('")\n', "")),
    ]


def test_bash_embedded_in_shell():
    # snakemake_shell embeds the bash grammar (not an injection), so bash
    # keywords are recognised even when format fields split the command -- the
    # `then`/`fi` of the if-statement are keywords despite the `{x}` field in
    # the condition.  The field name keeps its snakemake colour.
    example = (
        "rule r:\n"
        "    shell:\n"
        '        "if [ -f {x} ]; then echo; fi"\n'
    )
    highlights = get_highlights(example)
    assert highlights == [
        *(("rule", "keyword"), (" ", ""), ("r", "type"), (":\n", "")),
        *(("    ", ""), ("shell", "label"), (":\n", "")),
        # bash parses the whole command; leading `if` is overridden by the
        # parent string capture, but `then`/`fi` are keywords and the field
        # name stays a variable.
        *(('        "', ""), ("if", "string")),
        *((" [ -f {", "keyword"), ("x", "variable")),
        *(("} ]; ", "keyword"), ("then", "keyword")),
        *((" echo; ", "keyword"), ("fi", "keyword")),
        ('"\n', ""),
    ]
