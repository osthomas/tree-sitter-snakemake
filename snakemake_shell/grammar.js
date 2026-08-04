// Snakemake shell command sub-grammar (phase 1).
//
// Injected by the main snakemake grammar into the string_content of shell
// directive strings (see queries/snakemake/injections.scm).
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
// So a shell string is:  bash script text  +  {field}  +  {{ }} escapes.
// Phase 2 replaces the coarse `text` rule with real bash syntax; the
// format-field structure below is the part that stays.

module.exports = grammar({
    name: 'snakemake_shell',

    // Do not skip any whitespace: the injected content is raw string text
    // and every character is significant.
    extras: $ => [],

    rules: {
        source: $ => repeat(choice(
            $.format_field,
            $.escaped_brace,
            $.text
        )),

        // Python format field: {name}, {name!r}, {name:spec}, {name!r:spec}
        // with name optionally dotted / indexed.
        format_field: $ => seq(
            '{',
            field('name', $.name),
            optional(seq(
                '!',
                field('conversion', $.conversion)
            )),
            optional(seq(
                ':',
                optional(field('format_spec', $.format_spec))
            )),
            '}'
        ),

        // {{ or }} are escaped literal braces, not format delimiters.
        escaped_brace: $ => choice('{{', '}}'),

        // name: the variable being formatted, e.g. "input", "input[0]",
        // "wildcards.sample", "config['key']", "input[-1].name".
        // Structured into identifier / attribute / subscript nodes so editors
        // can highlight the parts (dot, brackets) like the Python grammar.
        // Kept permissive so that no valid format field produces a false error.
        name: $ => choice(
            $.identifier,
            $.attribute,
            $.subscript
        ),

        identifier: _ => /[_\p{XID_Start}][_\p{XID_Continue}]*/,

        // object.attribute  (dotted access; left-associative chaining)
        attribute: $ => prec.left(seq(
            field('object', choice($.identifier, $.attribute, $.subscript)),
            '.',
            field('attribute', $.identifier)
        )),

        // value[index]  (subscript access; index is kept permissive)
        subscript: $ => prec.left(seq(
            field('value', choice($.identifier, $.attribute, $.subscript)),
            '[',
            field('index', $.index),
            ']'
        )),

        // index: any run without ']' or '}', e.g. "0", "-1", "'key'", "0:2"
        index: _ => /[^\]}]+/,

        // Python conversion flag (!r !s !a); kept permissive (any single
        // non-brace char) so an unusual conversion never produces a false error.
        conversion: _ => /[^{}]/,

        // Python format-spec text: "q" (shlex.quote), "u" (unquoted),
        // ".2f", ">10", ...  A format spec may itself contain nested format
        // fields (e.g. {x:{width}}), handled recursively.
        format_spec: $ => repeat1(choice(
            $.format_field,
            /[^{}]+/
        )),

        // text: any run of non-brace characters (bash script body)
        text: $ => /[^{}]+/,
    }
});
