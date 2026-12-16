.. title:: Arguments

.. importdoc:: ../../api/confutils/defs.nim

Mark a field with [argument] to read it positionally. Arguments follow field declaration order; put a sequence last so it can collect the remaining values.

.. include:: ../../../examples/arguments.nim
  :code:

```sh
nim c -r examples/arguments.nim output first.txt second.txt -v
```

```text
first.txt,second.txt -> output verbose=true
```

Options can appear among positional values. The parser does not treat `--` as an end-of-options marker. Prefix a filename beginning with a dash with `./`, for example `./-notes.txt`.

A positional sequence is empty unless supplied. This example uses `onLoaded` to reject an empty source list; see [Reusing and Validating Configuration](../../design/configuration_design.html) for validation callbacks. A scalar argument without a default requires a value.

For arguments belonging to a particular operation, place them in a [subcommand](./subcommands.html) branch.
