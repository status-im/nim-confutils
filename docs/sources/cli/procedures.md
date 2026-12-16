.. title:: Procedures as CLIs

.. importdoc:: ../../api/confutils.nim

Use [dispatch] to expose a procedure as a CLI. Parameters become configuration fields, their pragmas describe the options, and parameter defaults become option defaults.

.. include:: ../../../examples/procedures.nim
  :code:

```sh
nim c -r examples/procedures.nim --name=Nim --count=2
```

Keep parameter types explicit, including parameters with defaults. The procedure remains callable from ordinary Nim code; `when isMainModule` runs the CLI only when the file is the main program.

For a small utility, [cli] defines and dispatches an anonymous procedure:

.. include:: ../../../examples/inline_cli.nim
  :code:

```sh
nim c -r examples/inline_cli.nim --name=Nim
```

Both forms accept `load` options, such as a version string, before the procedure's arguments or `do` block. Use a configuration object when you want [subcommands](./subcommands.html) or to pass configuration between application components.
