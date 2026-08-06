; inherits: python

; String literal content.  Direct directive-parameter strings are injected into
; a sub-grammar (snakemake_iostr / snakemake_shell); nested strings (e.g. inside
; expand(...) calls or keyword-argument values) are not injected and get a plain
; string highlight here.
(string_content) @string

; Compound directives
[
  "rule"
  "checkpoint"
  "module"
] @keyword

; rule/module/checkpoint names
(rule_definition
  name: (identifier) @type)

(module_definition
  name: (identifier) @type)

(checkpoint_definition
  name: (identifier) @type)

; Rule imports
(rule_import
  [
    "use"
    "rule"
    "from"
    "exclude"
    "as"
    "with"
  ] @keyword.import)

(rule_import
  (rule_import_list
    (identifier) @type))

(rule_import
  module_name: (identifier) @type)

(rule_import
  alias: (as_pattern_target) @type)

; Rule inheritance
(rule_inheritance
  [
    "use"
    "rule"
    "as"
    "with"
  ] @keyword
  name: (identifier) @type
  alias: (as_pattern_target) @type)

; Comments.  The `; inherits: python` line above is only resolved by editor
; query loaders (nvim-treesitter etc.); the tree-sitter CLI treats it as a
; comment, so the inherited `(comment) @comment` rule is spelled out here.
(comment) @comment

