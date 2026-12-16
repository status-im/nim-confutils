.. title:: Custom Types

.. importdoc:: ../api/confutils.nim, ../api/confutils/std/net.nim

To accept your own field type, define `parseCmdArg(T: type YourType, value: string): YourType`. Raise `ValueError` for invalid input. Add `completeCmdArg` to suggest values during shell completion.

.. include:: ../../examples/custom_types.nim
  :code:

```sh
nim c -r examples/custom_types.nim --level=debug --address=0.0.0.0 --port=9000
```

```text
debug 0.0.0.0:9000
```

Define the hooks before calling `load`, or export and import them from a module. The completion hook returns matching candidates; return an empty sequence when there are no useful suggestions. Defaults are values of the field's type, so the example constructs `LogLevel` directly and computes the loopback address at compile time.

The `confutils/std/net` module supplies parsing and completion hooks for `IpAddress` and `Port`. Import it instead of only `std/net` when using those types as configuration fields.

Parsing hooks also handle environment-variable values. Configuration files use the format's `readValue` support instead: if a custom type is loaded from TOML or JSON, provide a decoder for that format too.

See [Help and Completion](../sources/cli/help_and_completion.html) for connecting completion to a shell.
