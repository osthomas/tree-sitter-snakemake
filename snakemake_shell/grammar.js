// Simple Snakemake shell sub-grammar (phase 1).
//
// Injected by the main snakemake grammar into the string_content of *pure
// string* shell directives (e.g. `shell: "cat {input} > {output}"`), i.e.
// shell blocks whose argument is a single string literal rather than a dynamic
// Python expression.  See queries/snakemake/injections.scm for the routing.
//
// Reference: upstream/main parses wildcard interpolation inside the main
// grammar via `_wildcard_interpolation`
//   ({name}, {name.attr[idx]}, {name:flag})
// distinguished from wildcard definition by scanner sentinels.  This phase-1
// sub-grammar replicates that *interpolation* form as a standalone grammar.
// A later phase replaces the coarse `text` handling with real bash rules while
// keeping the `wildcard` node interface (name / flag fields) unchanged.
//
// Interpolation form (shell/message/script/notebook context):
//   {name}            simple reference
//   {name.attr[idx]}  attribute / subscript chain
//   {name:flag}       with format flag (e.g. :q)
//   {{                escaped literal {

module.exports = grammar({
    name: 'snakemake_shell',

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
            optional(seq(
                ':',
                field('flag', $.flag)
            )),
            '}'
        ),

        // {{ or }} are escaped literal braces, not wildcard delimiters.
        escaped_brace: $ => choice('{{', '}}'),

        // name: an identifier optionally followed by .attr and/or [index]
        // chains, e.g. "input", "input.a", "wildcards.sample", "input.a[0].b"
        name: $ => /[a-zA-Z_]\w*(?:\.[a-zA-Z_]\w*|\[\d+\])*/,

        // flag: single word, currently only "q" (quote whitespace)
        flag: $ => /\w+/,

        // text: any run of non-brace characters
        text: $ => /[^{}]+/,
    }
});
