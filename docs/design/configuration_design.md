.. title:: Reusing and Validating Configuration

.. importdoc:: ../api/confutils/defs.nim, ../api/confutils.nim

Use [flatten] to reuse a group of options while keeping a nested object in application code. The named-tuple form overrides selected defaults for the containing application.

.. include:: ../../examples/configuration_design.nim
  :code:

```sh
nim c -r examples/configuration_design.nim --log-level=debug --workers=4
```

```text
debug workers=4
```

`logging` stays a nested Nim field, but its `logLevel` option appears directly as `--log-level`. The reusable type defaults to `info`; the containing application overrides that to `warn`. A bare `flatten` exposes the same fields with their original defaults. Configuration files use the flattened layout too.

Mark runtime-only or derived fields with [ignore]. Confutils leaves `summary` out of loading and help generation.

## Validation and derived values

The `onLoaded` callback receives a mutable configuration after all sources and defaults have been applied. Use it to validate relationships between fields or compute derived values. Raise `ConfigurationError` to report invalid configuration through `load`'s error handling.

Try `--workers=0` to exercise this example's validation. For validation of one parsed value, a [custom type](./custom_types.html) can reject input earlier.

## Loading in a test or another program

`load` accepts `cmdLine` explicitly, so a caller can supply a `seq[string]` instead of reading the process arguments. Pass a fixed sequence in a test, or an empty one to load without command-line values.

Set `quitOnFailure = false` to raise `ConfigurationError` instead of printing an error and exiting on invalid input. `printUsage` is currently unused. Help and version requests still exit successfully. Environment variables are still consulted, so isolate them in tests. [defaults] also reads environment variables; it is not a way to bypass all input sources.

Register a `secondarySources` callback to read [configuration files](../sources/configuration_files.html). Use `onLoaded` for validation after all sources have been applied.

## Command branches

For branches selected by a user-facing command, use the explicit [command] pattern from [Subcommands](../sources/cli/subcommands.html). The [implicitlySelectable] pragma is currently reserved; it does not activate a branch when a branch-specific option is supplied.
