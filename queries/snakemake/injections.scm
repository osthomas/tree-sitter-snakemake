; inherits: python

; Snakemake has some magic on strings, which follows a specific grammar and gets exclusive injection.
; Routing is by explicit whitelist of directive names (the directive `name` field is an anonymous
; token, so the rules below match the directive node's text directly):
;   - shell/message -> snakemake_shell (Python format-field interpolation):
;     for both a single string and concatenated strings
;   - wildcard-capable directives (input, output, log, params, ...) -> snakemake_iostr
;     (wildcard definition): for single strings only, either a positional parameter or a
;     keyword-argument value (direct children of directive_parameters; see the nested-string note below)
;
; The split follows how Snakemake actually treats the strings:
;   - shell: and message: are expanded with `format_wildcards` (jobs.py) using Python's
;     string.Formatter, so the full format minilanguage applies: {output.d}, {input[0]},
;     {params[key]}, {wildcards.sample}, and the :q/:u quoting flags.  The snakemake_shell
;     sub-grammar therefore models Python format fields (name/attribute/subscript + conversion + format_spec).
;   - input/output/log/benchmark/params/conda/container/singularity/containerized are expanded
;     with `apply_wildcards` (WILDCARD_REGEX), where the wildcard name is [.\w]+ (dotted
;     identifiers, no subscripts) with an optional {name,constraint} regex.  Subscript access like
;     {sample[i]} is NOT valid there, so snakemake_iostr models only identifier/attribute chains
;     (no subscript, no flag).
;     script:/notebook: paths are expanded with `utils.format(path, wildcards=..., params=...)`
;     which only makes {params.x} / {wildcards.y} available; those are simple attribute chains
;     too, so they share snakemake_iostr.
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

; ---- shell/message -> snakemake_shell (Python format-field interpolation, single + concatenated) ----
((directive
  name: ["shell" "message"]
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_shell"))

((directive
  name: ["shell" "message"]
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_shell"))

; ---- wildcard-capable directives -> snakemake_iostr (single strings only) ----
; Directives whose string values are wildcard-definition file patterns (input/output/log/
; benchmark) or simple {params.x}/{wildcards.y} references (params/script/notebook), all
; expanded without Python format-field access, so no subscripts.
((directive
  name: [
    "benchmark"
    "conda"
    "container"
    "containerized"
    "input"
    "log"
    "notebook"
    "output"
    "params"
    "script"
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
    "notebook"
    "output"
    "params"
    "script"
    "singularity"
  ]
  (directive_parameters
    (keyword_argument (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_iostr"))
