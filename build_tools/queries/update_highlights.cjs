#!/usr/bin/env node

const fs = require("fs")
const path = require("path")

const root = path.resolve(__dirname, "..", "..")
const dataPath = path.join(root, "highlights.json")
const directivesPath = path.join(root, "directives.json")
const templatePath = path.join(root, "build_tools", "queries", "highlights.template.scm")
const outputPath = path.join(root, "queries", "snakemake", "highlights.scm")

const messageTemplatePath = path.join(root, "build_tools", "queries", "highlights.message.template.scm")
const messageOutputPath = path.join(root, "snakemake_message", "queries", "highlights.scm")

// The format-field highlight rules are shared by snakemake_message and
// snakemake_shell.  The shell highlights additionally embed the bash
// highlights from tree-sitter-bash (a dev dependency).
const formatFieldTemplatePath = path.join(root, "build_tools", "queries", "highlights.format-field.template.scm")
const bashHighlightsPath = path.join(root, "node_modules", "tree-sitter-bash", "queries", "highlights.scm")
const shellOutputPath = path.join(root, "snakemake_shell", "queries", "highlights.scm")

const data = JSON.parse(fs.readFileSync(dataPath, "utf8"))
const directives = JSON.parse(fs.readFileSync(directivesPath, "utf8"))
const template = fs.readFileSync(templatePath, "utf8").trimEnd()
const current = fs.existsSync(outputPath) ? fs.readFileSync(outputPath, "utf8") : ""
const messageTemplate = fs.readFileSync(messageTemplatePath, "utf8").trimEnd()
const formatFieldTemplate = fs.readFileSync(formatFieldTemplatePath, "utf8").trimEnd()
const bashHighlights = fs.readFileSync(bashHighlightsPath, "utf8").trimEnd()
const messageCurrent = fs.existsSync(messageOutputPath) ? fs.readFileSync(messageOutputPath, "utf8") : ""
const shellCurrent = fs.existsSync(shellOutputPath) ? fs.readFileSync(shellOutputPath, "utf8") : ""

// Render a tree-sitter predicate that matches any generated keyword in a
// stable order. Keeping the sort here makes highlight updates reviewable.
function renderAnyOf(capture, items) {
    const unique = [...new Set(items)].sort()
    return `(#any-of? ${capture}\n${unique.map(item => `  "${item}"`).join("\n")})`
}

// Escape regex metacharacters so a generated job parameter name is never
// interpreted as pattern syntax.
function escapeRegex(text) {
    return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
}

// Render the `#match?` predicate used to label job-parameter references in
// format fields of the shell sub-grammar.  Names are prefix-matched so that
// attribute/index access (input.a, wildcards.sample, config['key']) labels too.
//
// NOTE: nvim's `#match?` compiles the pattern in Vim's very-magic mode (`\v`),
// where `(?:...)` is rejected ("Misplaced ?").  Use a plain capturing group
// `(...)`, which both the tree-sitter CLI (Rust regex) and nvim accept.
function renderJobParamsMatch(capture) {
    const names = [...new Set(data.job_params)].sort()
    return `(#match? ${capture} "^(${names.map(escapeRegex).join("|")})")`
}

// Render bracketed string alternatives for directive names in the generated
// query patterns. The indentation arguments match each surrounding query shape.
function renderChoices(items, itemIndent = "      ", closeIndent = "    ") {
    const unique = [...new Set(items)].sort()
    return `[\n${unique.map(item => `${itemIndent}"${item}"`).join("\n")}\n${closeIndent}]`
}

// The hand-written template stays in `build_tools/queries/*.template.*`. This script appends
// data-driven query fragments so queries/snakemake/highlights.scm can remain
// the checked-in, editor-ready query file.
const generated = `
; ---------------------------------------------------------------------------
; GENERATED FROM highlights.json. Do not edit this section by hand.
; ---------------------------------------------------------------------------

; Top-level Snakemake directives
(module
  (directive
    name: ${renderChoices([...directives.params, ...directives.python], "      ", "    ")} @keyword))

; Rule and use-rule parameter directives
(rule_body
  (directive
    name: ${renderChoices(directives.statements.rule.params, "      ", "    ")} @label))

(rule_import
  body: (rule_body
    (directive
      name: ${renderChoices(directives.statements.rule.params, "        ", "      ")} @label)))

(rule_inheritance
  body: (rule_body
    (directive
      name: ${renderChoices(directives.statements.rule.params, "        ", "      ")} @label)))

; Rule terminal directives (run, shell, script, ...)
(rule_body
  (directive
    name: ${renderChoices([
    ...directives.statements.rule.run.python,
    ...directives.statements.rule.run.shell,
], "      ", "    ")} @label))

; Module directives
(module_body
  (directive
    name: ${renderChoices(directives.statements.module.params, "      ", "    ")} @label))

; Snakemake classes and exceptions
((identifier) @type
  ${renderAnyOf("@type", data.classes)})

; Snakemake objects available in Python regions
((identifier) @variable.builtin
  ${renderAnyOf("@variable.builtin", data.builtin_objects)})

; Job parameter objects used in run-style blocks (eg. within 'run:')
; Structural (block ...) patterns instead of #has-ancestor? "directive" "block":
; the tree-sitter CLI/highlight crate does not evaluate that general predicate
; (nvim does), so a structural pattern renders identically everywhere.
; The (_ ...) pattern covers identifiers nested one expression level deep
; (threads + 5, x = input, params["k"], ...).
(block
  (expression_statement
    (identifier) @label
    ${renderAnyOf("@label", data.job_params)}))
(block
  (expression_statement
    (_ (identifier) @label
       ${renderAnyOf("@label", data.job_params)})))

; Attribute access on job parameters, e.g. output.foo
(attribute
  object: (identifier) @label
  attribute: (identifier) @variable
  ${renderAnyOf("@label", data.job_params)})

; Attribute access on rules/checkpoints objects, e.g. rules.foo
(attribute
  object: (identifier) @variable.builtin
  attribute: (identifier) @variable
  (#any-of? @variable.builtin "rules" "checkpoints"))

; checkpoints.foo.get
(attribute
  object: (attribute
    object: (identifier) @variable.builtin
    attribute: (identifier) @variable)
  attribute: (identifier) @function.builtin
  (#eq? @variable.builtin "checkpoints")
  (#eq? @function.builtin "get"))

; Snakemake helper functions used in Python regions
(call
  function: (identifier) @function.builtin
  ${renderAnyOf("@function.builtin", data.helper_functions)})
`.trim()

// The shell sub-grammar's highlights derive from the same highlights.json
// `job_params`, so the list is not duplicated in the query file.
const shellGenerated = `
; ---------------------------------------------------------------------------
; GENERATED FROM highlights.json. Do not edit this section by hand.
; ---------------------------------------------------------------------------

; Job-parameter references -> label (input/output/wildcards/...)
((format_field (name) @label)
  ${renderJobParamsMatch("@label")})
`.trim()

const updated = `${template}\n\n${generated}\n`
const messageUpdated = `${messageTemplate}\n\n${formatFieldTemplate}\n\n${shellGenerated}\n`
const shellUpdated = `${bashHighlights}\n\n${formatFieldTemplate}\n\n${shellGenerated}\n`

if (process.argv.includes("--check")) {
    if (updated !== current) {
        process.stderr.write("queries/snakemake/highlights.scm is out of date. Run: node build_tools/queries/update_highlights.cjs\n")
        process.exit(1)
    }
    if (messageUpdated !== messageCurrent) {
        process.stderr.write("snakemake_message/queries/highlights.scm is out of date. Run: node build_tools/queries/update_highlights.cjs\n")
        process.exit(1)
    }
    if (shellUpdated !== shellCurrent) {
        process.stderr.write("snakemake_shell/queries/highlights.scm is out of date. Run: node build_tools/queries/update_highlights.cjs\n")
        process.exit(1)
    }
    process.exit(0)
}

fs.writeFileSync(outputPath, updated)
fs.mkdirSync(path.dirname(messageOutputPath), { recursive: true })
fs.writeFileSync(messageOutputPath, messageUpdated)
fs.mkdirSync(path.dirname(shellOutputPath), { recursive: true })
fs.writeFileSync(shellOutputPath, shellUpdated)
