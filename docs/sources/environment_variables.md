.. title:: Environment Variables

.. importdoc:: ../api/confutils.nim, ../api/confutils/defs.nim

Confutils reads environment variables for options not supplied on the command line. Environment values override [configuration files](./configuration_files.html) and declared defaults, using the same parsers as command-line values.

.. include:: ../../examples/configuration_sources.nim
  :code:

On a POSIX shell:

```sh
BOOK_LOG_LEVEL=debug BOOK_PEER='alpha, beta' nim c -r examples/configuration_sources.nim --log-level=warn
```

```text
warn peers=alpha,beta
```

## Variable names

`envVarsPrefix = "BOOK"` makes the environment-variable names predictable. Confutils uppercases the prefix and option name, replacing dashes and spaces with underscores: `log-level` becomes `BOOK_LOG_LEVEL`. Without an explicit prefix, it uses the executable or script name. [constructEnvKey] exposes the conversion.

Variable names follow the option's external [name], not necessarily its Nim field name. Short option abbreviations do not affect them.

## Multiple values

[envVarValueSep] splits a variable into repeated values and trims spaces and tabs around each value. It applies to environment variables, not command-line arguments. Without a separator, the whole variable is parsed as one value.

In the example, `BOOK_PEER` supplies two peers. Supplying `--peer=gamma` on the command line instead yields only `gamma`; confutils does not append the environment's peers.
