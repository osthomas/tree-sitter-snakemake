// Sub-grammar for Snakemake wildcard patterns embedded in strings.
// Injected by the main snakemake grammar's injections.scm into string_content
// nodes inside wildcard-capable directives (input, output, log, params, conda,
// container, script, notebook, ...).
//
// Handles the wildcard-definition form:
//   {name}            plain wildcard
//   {name.attr}       dotted wildcard name (e.g. {params.x}, {wildcards.y})
//   {name,constraint} wildcard with regex constraint
//   {{                escaped literal {
//
// NOTE: this sub-grammar intentionally does NOT model Python format-field
// access.  Snakemake expands these strings with `apply_wildcards`, whose name
// regex is [.\w]+ (dotted identifiers, no subscripts, no format flags), so
// `{sample[i]}`, `{input:q}` etc. are NOT valid here.  Subscript/index and
// :q/:u flags belong to snakemake_shell, which is injected into shell:/message:
// where Python's string.Formatter applies.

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
            optional(seq(',', field('constraint', $.constraint))),
            '}'
        ),

        // {{ or }} are escaped literal braces, not wildcard delimiters.
        escaped_brace: $ => choice('{{', '}}'),

        // name: an identifier optionally followed by .attr chains,
        // e.g. "sample", "params.x", "wildcards.sample".
        // Structured into identifier / attribute nodes so editors
        // can highlight the parts (dot) like the Python grammar.
        name: $ => choice(
            $.identifier,
            $.attribute
        ),

        identifier: _ => /[a-zA-Z_]\w*/,

        // object.attribute  (dotted access; left-associative chaining)
        attribute: $ => prec.left(seq(
            field('object', choice($.identifier, $.attribute)),
            '.',
            field('attribute', $.identifier)
        )),

        // constraint: everything that is not a brace, allowing {N} and {N,M}
        // regex quantifiers to nest one level, e.g. "\w+", "[A-Z]+", "(?:\d{2})",
        // "a{3,5}" — mirrors Snakemake's WILDCARD_REGEX constraint clause
        // ([^{}]+ | \{\d+(,\d+)?\})*.
        constraint: $ => /(?:[^{}]|\{\d+(,\d+)?\})+/,

        // text: any run of non-brace characters
        text: $ => /[^{}]+/,
    }
});
