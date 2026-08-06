// Sub-grammar for Snakemake wildcard patterns embedded in strings.
// Injected by the main snakemake grammar's injections.scm into string_content
// nodes inside wildcard-definition directives (input, output, log, benchmark,
// params, conda, container, singularly, containerized).
//
// Handles the wildcard-definition form:
//   {name}            plain wildcard (name is a Python identifier)
//   {name,constraint} wildcard with regex constraint
//   {{                escaped literal {
//
// NOTE: this sub-grammar intentionally does NOT model Python format-field
// access.  Snakemake expands these strings with `apply_wildcards`, whose name
// is validated as a plain identifier (letters/digits/underscores): dotted
// names like `{params.x}` fail with "bad character in group name" and
// `{output.a}` raises a WildcardError, and subscripts/format flags never
// match.  Attribute/subscript/index/`:q`/`:u` access belongs to
// snakemake_shell, which is injected into shell:/message:/script:/notebook:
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
            field('name', $.identifier),
            optional(seq(',', field('constraint', $.constraint))),
            '}'
        ),

        // {{ or }} are escaped literal braces, not wildcard delimiters.
        escaped_brace: $ => choice('{{', '}}'),

        // name: a plain Python identifier, e.g. "sample".
        identifier: _ => /[a-zA-Z_]\w*/,

        // constraint: everything that is not a brace, allowing {N} and {N,M}
        // regex quantifiers to nest one level, e.g. "\w+", "[A-Z]+", "(?:\d{2})",
        // "a{3,5}" — mirrors Snakemake's WILDCARD_REGEX constraint clause
        // ([^{}]+ | \{\d+(,\d+)?\})*.
        constraint: $ => /(?:[^{}]|\{\d+(,\d+)?\})+/,

        // text: any run of non-brace characters
        text: $ => /[^{}]+/,
    }
});
