// Sub-grammar for Snakemake wildcard patterns embedded in strings.
// Injected by the main snakemake grammar's injections.scm into string_content
// nodes inside wildcard-capable directives (input, output, shell, etc.).
//
// Handles two wildcard forms:
//   Definition  (input/output/log/benchmark/conda):
//     {name}            plain wildcard
//     {name,constraint} wildcard with regex constraint
//     {{                escaped literal {
//
//   Interpolation (shell/script/message/notebook):
//     {name}            simple reference
//     {name.attr[idx]}  attribute / subscript chain
//     {name:flag}       with format flag (e.g. :q)
//     {{                escaped literal {

module.exports = grammar({
    name: 'snakemake_iostr',

    // Do not skip any whitespace: the injected content is raw string text
    // and every character is significant.
    extras: $ => [],

    rules: {
        source: $ => repeat(choice(
            $.wildcard,
            $.escaped_brace,
            $.text
        )),

        wildcard: $ => seq(
            '{',
            field('name', $.name),
            optional(choice(
                seq(',', field('constraint', $.constraint)),
                seq(':', field('flag', $.flag))
            )),
            '}'
        ),

        // {{ or }} are escaped literal braces, not wildcard delimiters.
        escaped_brace: $ => choice('{{', '}}'),

        // name: an identifier optionally followed by .attr and/or [index] chains,
        // e.g. "input", "input.a", "wildcards.sample", "input.a[0].b".
        // Structured into identifier / attribute / subscript nodes so editors
        // can highlight the parts (dot, brackets) like the Python grammar.
        name: $ => choice(
            $.identifier,
            $.attribute,
            $.subscript
        ),

        identifier: _ => /[a-zA-Z_]\w*/,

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

        // constraint: everything that is not a brace, allowing {N} quantifiers
        // e.g. "\w+", "[A-Z]+", "(?:\d{2})"
        constraint: $ => /(?:[^{}]|\{\d+\})+/,

        // flag: single word, currently only "q" (quote whitespace)
        flag: $ => /\w+/,

        // text: any run of non-brace characters
        text: $ => /[^{}]+/,
    }
});
