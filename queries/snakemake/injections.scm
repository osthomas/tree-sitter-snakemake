; inherits: python

; Snakemake has some magic on strings, which follows a specific grammar and gets exclusive injection.
; Routing is by explicit whitelist of directive names (the directive `name` field is an anonymous
; token, so the rules below match the directive node's text directly):
;   - shell/message/script/notebook -> snakemake_shell (Python format-field interpolation):
;     for both a single string and concatenated strings
;   - wildcard-definition directives (input, output, log, params, ...) -> snakemake_iostr
;     (wildcard definition): for single strings only, either a positional parameter or a
;     keyword-argument value (direct children of directive_parameters; see the nested-string note below)
;
; The split follows how Snakemake actually treats the strings:
;   - shell: and message: are expanded with `format_wildcards` (jobs.py) using Python's
;     string.Formatter, so the full format minilanguage applies: {output.d}, {input[0]},
;     {params[key]}, {wildcards.sample}, and the :q/:u quoting flags.  The snakemake_shell
;     sub-grammar therefore models Python format fields (name/attribute/subscript + conversion + format_spec).
;     script:/notebook: paths are expanded with `utils.format(path, wildcards=..., params=...)`
;     (jobs.py `_path_to_source_file`, notebook.py) — the same string.Formatter semantics,
;     restricted to wildcards/params — so they share snakemake_shell (single strings only,
;     since these are file paths).
;   - input/output/log/benchmark/params/conda/container/singularity/containerized are expanded
;     with `apply_wildcards` (WILDCARD_REGEX), where the wildcard name is validated as a plain
;     Python identifier (letters/digits/underscores).  Dotted names like {params.x} fail with
;     "bad character in group name", subscripted names like {sample[i]} never match, and
;     {name:q} flags are not part of the pattern — so snakemake_iostr models only an identifier
;     plus an optional {name,constraint} regex.
;   - wrapper:/cwl:/template_engine: values are tags/paths, not format strings: no injection.
;   - envmodules: are plain module names (e.g. "bio/bwa/0.7.9"), no wildcards/format: no injection.
;
; iostr deliberately does NOT inject concatenated strings:
; the multi-line block form of input/output parses as a concatenated_string and a wildcard may span the boundary (e.g. 'aaa/{s' 'th}.else'),
; which cannot be highlighted when each fragment is injected separately.
; Shell/message keep the concatenated injection because multi-line shell commands are the normal way to write them;
; a boundary-spanning field there simply renders imperfectly.
;
; iostr also does NOT inject strings nested inside expressions/functions,
; e.g. `input: expand("x_{sample}")`, `output: file_path.genomedb("{dbname}") / "pan..{site}.tsv"`,
; or `params: x = lambda _: str(foo("{a}"))`.  Only strings that sit as a *direct* child of the
; directive_parameters (a positional parameter or a keyword-argument value) get the wildcard
; sub-grammar; nested strings get a plain string highlight from the main grammar.
;
; Why the boundary: tree-sitter query child patterns match *direct children only*, so there is no
; structural way to say "a string anywhere under directive_parameters".  The alternative, the
; `#has-ancestor?` predicate, IS supported by nvim but is silently ignored by the tree-sitter CLI
; 0.26.8 (which only evaluates #match? / #not-match? / #any-of? / #eq?) — so the CLI test
; (`tree-sitter highlight --html`) would diverge from the editor, and the shell string (which also
; sits under directive_parameters) could not be excluded without #not-has-ancestor? (which nvim
; lacks).  Enumeration of every wrapper chain is impractical (75 distinct paths across the real
; Snakemake files we checked).  A scanner-emitted marker token (e.g. a SHELL_STRING_START flag)
; would restore full coverage with consumer-independent behaviour, but it only pays off for nested
; strings — which we accepted to leave unhighlighted — and it would re-introduce the very
; string-interior scanner state this injection design was chosen to avoid.

; ---- shell/message/script/notebook -> snakemake_shell (Python format-field interpolation) ----
; shell:/message: are expanded with `format_wildcards` (jobs.py) using Python's
; string.Formatter, so the full format minilanguage applies: {output.d}, {input[0]},
; {params[key]}, {wildcards.sample}, and the :q/:u quoting flags.
; script:/notebook: paths are expanded with `utils.format(path, wildcards=..., params=...)`
; — the same string.Formatter semantics, restricted to wildcards/params — so they share
; the format-field grammar (single strings only, since these are file paths).
((directive
  name: ["shell" "message" "script" "notebook"]
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_shell"))

((directive
  name: ["shell" "message"]
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_shell"))

; ---- wildcard-definition directives -> snakemake_iostr (single strings only) ----
; input/output/log/benchmark/params/conda/container/singularity/containerized are expanded
; with `apply_wildcards` (WILDCARD_REGEX), where the wildcard name is validated as a plain
; Python identifier (letters/digits/underscores); dotted or subscripted names like
; {params.x} / {sample[i]} are rejected at runtime, so the sub-grammar only models
; identifier + optional {name,constraint}.
((directive
  name: [
    "benchmark"
    "conda"
    "container"
    "containerized"
    "input"
    "log"
    "output"
    "params"
    "singularity"
  ]
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_iostr"))

; keyword-argument single string: a = "{sample}.txt"
((directive
  name: [
    "benchmark"
    "conda"
    "container"
    "containerized"
    "input"
    "log"
    "output"
    "params"
    "singularity"
  ]
  (directive_parameters
    (keyword_argument (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_iostr"))
