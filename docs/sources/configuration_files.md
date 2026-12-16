.. title:: Configuration Files

.. importdoc:: ../api/confutils.nim

Confutils uses serialization packages to read files. Install the formats used by this example:

```sh
nimble install toml_serialization json_serialization
```

.. include:: ../../examples/configuration_files.nim
  :code:

`secondarySources` runs after command-line parsing. The callback can inspect `configFile`, open that path, and register values with [addConfigFile]. `SecondarySources` is generated for the configuration type inside `load`, so declare the callback inline.

Import each format's `pkg/results` module: confutils uses `Opt` fields internally to distinguish absent keys from supplied values. A field in your configuration may itself use `Option[T]` or `Opt[T]`. This example keeps the file-path field as `Option[string]` so both serializers can read its type, converting to `InputFile` when opening the file.

## File layout

Keys use the external option names, including dashes. A non-default command has a named table in TOML:

.. include:: ../../examples/service.toml
  :code: toml

The same structure in JSON:

.. include:: ../../examples/service.json
  :code: json

```sh
nim c -r examples/configuration_files.nim --config-file=examples/service.toml serve
nim c -r examples/configuration_files.nim --config-file=examples/service.json serve
```

Both print `debug port=9000 label=local`. Add `--port=9100` after `serve` to override the file's port. `BOOK_LOG_LEVEL` also overrides the file, but not a command-line value.

Select the command on the command line; the file supplies its options. Nested commands map to nested tables or objects. Options of the **default command** go directly in the containing table, without a table named after that command. Here `check` is the default, so `serve` gets its own table.

## Other inputs

[addConfigFileContent] accepts a string instead of opening a file. [addConfigFileWithParams] and [addConfigFileContentWithParams] forward format-specific reader settings. File and deserialization failures become `ConfigurationError` and follow `load`'s error-handling policy.

Custom command-line parsers do not define file decoding. A custom type also needs the selected format's serialization support; see [Custom Types](../design/custom_types.html).
