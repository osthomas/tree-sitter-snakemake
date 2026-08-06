// Snakemake shell command sub-grammar (phase 2: bash embedded).
//
// Injected by the main snakemake grammar into the string_content of shell
// directive strings (see queries/snakemake/injections.scm).  shell: strings
// are executed as bash scripts, so this grammar embeds the tree-sitter-bash
// grammar and adds recognition of Python format fields on top.
//
// Semantics follow the actual Snakemake implementation:
//   - src/snakemake/shell.py: the command is executed with bash (default,
//     with a `set -euo pipefail;` prefix), so the literal text is a bash
//     script;
//   - src/snakemake/utils.py `format()`: the `{...}` parts are Python
//     format fields (SequenceFormatter / QuotedFormatter), not input/output
//     wildcards.  A field is `{name!conversion:format_spec}`; a format spec
//     ending in `q` quotes with shlex.quote, ending in `u` stays unquoted.
//   - `{{` / `}}` are escaped literal braces (format() requires repeating
//     braces not used for variable access).
//
// Because format() runs on the string BEFORE bash sees it, every `{...}` is a
// format field; bash's own `{ ...; }` block grouping is reached via the
// escaped `{{ ...; }}`.  So a word position in the embedded bash grammar also
// accepts a format field.

const BASH = require("tree-sitter-bash/grammar")

module.exports = grammar(BASH, {
    name: 'snakemake_shell',

    // bash's extras (whitespace, comments, line continuations) apply: the
    // embedded content is a real bash script.

    rules: {
        // A word position in bash may also be a Python format field, or an
        // escaped brace.  The high precedence lets the `{` of a format field
        // win over bash's own `{` special-character / block / brace-expansion
        // handling.
        _literal: ($, original) => choice(
            prec(3, $.escaped_brace),
            prec(2, $.format_field),
            original,
        ),

        // {{ or }} are escaped literal braces (format() requires repeating
        // braces not used for variable access), i.e. bash sees a plain `{`
        // or `}`.
        escaped_brace: $ => choice('{{', '}}'),

        // In a snakemake shell string a single `{` at a statement position is
        // a format field, not a bash `{ ...; }` block (a real block is written
        // `{{ ...; }}`).  So only the `(( ... ))` arithmetic form of
        // compound_statement remains; this lets a pipeline that starts with a
        // field, e.g. `{input} | grep foo`, parse as commands.
        compound_statement: $ => seq(
          '((',
          repeat(seq(
            $._arithmetic_expression,
            ',',
          )),
          $._arithmetic_expression,
          '))'),

        format_field: $ => seq(
            '{',
            field('name', $.name),
            optional(seq(
                '!',
                field('conversion', $.conversion),
            )),
            optional(seq(
                ':',
                optional(field('format_spec', $.format_spec)),
            )),
            '}',
        ),

        name: $ => choice(
            $.identifier,
            $.attribute,
            $.subscript,
        ),

        identifier: _ => /[_\p{XID_Start}][_\p{XID_Continue}]*/,

        attribute: $ => prec.left(seq(
            field('object', choice($.identifier, $.attribute, $.subscript)),
            '.',
            field('attribute', $.identifier),
        )),

        subscript: $ => prec.left(seq(
            field('value', choice($.identifier, $.attribute, $.subscript)),
            '[',
            field('index', $.index),
            ']',
        )),

        index: _ => /[^\]}]+/,

        conversion: _ => /[^{}]/,

        format_spec: $ => repeat1(choice(
            $.format_field,
            /[^{}]+/,
        )),
    }
});
