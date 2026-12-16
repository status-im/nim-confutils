.. title:: Welcome to Confutils!

Confutils manages your application's runtime configuration across command-line arguments, environment variables, and configuration files. Define your options once as a Nim object, and confutils combines values from these sources according to their priority.

Annotate the object's fields with pragmas, then load the configuration. Confutils generates the command-line parser and help configuration at compile time from the same definition.

## Install

You need Nim 2.2.10 or newer and a C compiler. Add confutils to your project:

```sh
nimble install confutils
```

For a Nimble package, add `requires "confutils >= 0.2.0"` to its `.nimble` file.

## Your first CLI

Save this as `hello.nim`, or run `examples/hello.nim` from this repository:

.. include:: ../examples/hello.nim
  :code:

Each field becomes an option. `desc` supplies help text, and `defaultValue` supplies a fallback. `Hello.load()` reads the program's arguments and returns a populated object.

```sh
nim c -r hello.nim --name=Nim --count=2
```

```text
Hello Nim
Hello Nim
```

Help is built in:

```sh
./hello --help
```

When input is invalid, confutils prints an error and exits with a failure status. Your application can use the loaded fields directly.

## Where configuration values come from

The same object can receive values from three input sources. For each option, confutils uses the first source that supplies it:

1. [Command-line arguments](./sources/cli/options.html).
2. [Environment variables](./sources/environment_variables.html).
3. [Configuration files](./sources/configuration_files.html), registered as secondary sources.

If none supplies a value, confutils uses the field's declared default. A required field without a value causes an error.

This lets a configuration file hold persistent settings, environment variables adapt them to a deployment, and command-line options override them for one run. A sequence supplied on the command line is collected there; lower-priority sources do not append more values to it.

Continue with [options](./sources/cli/options.html) and [arguments](./sources/cli/arguments.html) to build your CLI, or see [Procedures as CLIs](./sources/cli/procedures.html) for a smaller interface defined by a procedure.

