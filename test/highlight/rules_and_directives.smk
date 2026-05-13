configfile: "c.yaml"
# ^^^^^^^^ keyword

rule ruleA:
    # comment
    input: a = "b",
        b = "c",
        c = "{sample}.txt",
        #     ^^^^^^ variable
    output: "{sample}.tsv",
#             ^^^^^^ variable
# comment
        # comment
        d = "d"
    shell:
#   ^^^^^ label
        "cat {input:q} > {output.d:q}"
#             ^^^^^ label
#                         ^^^^^^^^ label
        f"{input:d}"
#          ^^^^^ !label
        "{input}"
#         ^^^^^ label

threads = 3
#^^^^^^ !label

if True:
    rule B:
#   ^^^^ keyword
#        ^ type
        input: "a"
#       ^^^^^ label
else:
    # branch
    rule B:
#   ^^^^ keyword
#        ^ type
        input: "b"
#       ^^^^^ label

checkpoint X:
# ^^^^^^^^ keyword
    input: 1
#    ^^^^^ label
    output: 2
#   ^^^^^ label

rule pyrefs:
#^^^^ keyword
#    ^^^^^^ type
    run:
        rules.foo
#       ^^^^^ variable.builtin
#             ^^^ variable
        checkpoints.bar.get
#       ^^^^^^^^^^^ variable.builtin
#                   ^^^ variable
#                       ^^^ function.builtin
        output.foo
#       ^^^^^^ label
#              ^^^ variable
        input.bar
#       ^^^^^ label
#             ^^^ variable
        Path
#       ^^^^ type
        WorkflowError
#       ^^^^^^^^^^^^^ type
        snakemake
#       ^^^^^^^^^ variable.builtin
        access
#       ^^^^^^ variable.builtin
        expand("x")
#       ^^^^^^ function.builtin
