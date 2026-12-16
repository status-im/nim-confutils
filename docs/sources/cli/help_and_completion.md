.. title:: Help and Completion

.. importdoc:: ../../api/confutils/defs.nim

Help comes from the same fields that define parsing. Keep [desc] short; use [longDesc] for an explanation below the option and [separator] to introduce a group.

.. include:: ../../../examples/help_and_completion.nim
  :code:

```sh
nim c -r examples/help_and_completion.nim --help
nim c -r examples/help_and_completion.nim --help=debug
nim c -r examples/help_and_completion.nim --version
```

A nonempty `version` enables `--version`. `copyrightBanner` appears above help. `defaultValueDesc` replaces the help's display of a default without changing the value.

[debug] options appear only with `--help=debug`. [hidden] options remain accepted but are omitted from help. [obsolete] options are hidden and produce a warning when supplied on the command line; its string tells the user what to use instead.

Subcommands have help for their own options: place `--help` after the command path.

## Shell completion

Confutils responds to the `COMP_LINE` and `COMP_POINT` environment variables used by Bash completion. Register the compiled program as an external completion command:

```sh
nim c --outdir:build/examples examples/help_and_completion.nim
complete -C "$PWD/build/examples/help_and_completion" help_and_completion
```

Make the executable available on your `PATH` when invoking it by that name. Bash can then request option names and values as you press Tab. `OutFile` supplies path suggestions; enums suggest their members, and [custom types](../../design/custom_types.html) can provide a `completeCmdArg` hook.

Completion requests return from `load` before ordinary configuration loading, with a default-initialized object. They do not exit the program. Keep application work behind an entry-point guard that detects `COMP_LINE` if completing your program would otherwise perform actions; module initialization should also stay free of side effects.
