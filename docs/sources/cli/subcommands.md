.. title:: Subcommands

.. importdoc:: ../../api/confutils/defs.nim

A case object describes a command tree. Mark an enum discriminator with [command]; each enum value names a subcommand, and fields in its branch belong to that command.

.. include:: ../../../examples/subcommands.nim
  :code:

```sh
nim c -r examples/subcommands.nim
nim c -r examples/subcommands.nim --verbose status --short
nim c -r examples/subcommands.nim remote add https://example.com/repo
nim c -r examples/subcommands.nim remote --help
```

Fields outside the case branches are shared options. Put them before the discriminator. A nested discriminator adds another level, such as `remote add`.

[defaultValue] selects the command used when no command is supplied: `status` at the root and `list` under `remote` in this example. Each level has its own generated help.

The loaded configuration is still a Nim case object. Inspect the discriminator before accessing branch-specific fields, as the final `case` statements do.

[Configuration Files](../configuration_files.html) explains how the command tree maps to tables and objects in files.
