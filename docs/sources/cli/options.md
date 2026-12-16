.. title:: Options

.. importdoc:: ../../api/confutils/defs.nim

An object's fields define its options. Use [name] for an external spelling such as `--dry-run`, and [abbr] for a short spelling such as `-u`.

.. include:: ../../../examples/cli_options.nim
  :code:

```sh
nim c -r examples/cli_options.nim --user=ana --dry-run --tag=nim --tag=cli
```

```text
ana retries=3 dry-run=true
tags=nim,cli label=(none)
```

A boolean switch accepts `--dry-run` or an explicit value such as `--dry-run=false`. A `seq[T]` collects repeated occurrences, parsing each value as `T`.

Scalar types such as `string` and `int` require input unless they have a default. A plain boolean defaults to `false`, and a sequence defaults to empty. To require a nonempty sequence, validate it in `onLoaded`, as shown in [Arguments](./arguments.html). The [required] pragma is currently reserved and does not change loading behavior.

`Option[T]` from `std/options` and `Opt[T]` from `results` represent an absent value explicitly. Both are available through `import confutils`. Use `isSome`, `isNone`, or `get` to inspect them.

[defaultValue] is a Nim expression, not a string parsed as command-line input. [defaultValueDesc] changes only how the default is described in help.

See [Getting Started](../../intro.html#where-configuration-values-come-from) for how command-line values interact with environment variables and files.
