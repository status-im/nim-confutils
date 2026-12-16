# confutils
# Copyright (c) 2018-2024 Status Research & Development GmbH
# Licensed under either of
#  * Apache License, version 2.0, ([LICENSE-APACHE](LICENSE-APACHE))
#  * MIT license ([LICENSE-MIT](LICENSE-MIT))
# at your option.
# This file may not be copied, modified, or distributed except according to
# those terms.

import
  std/options

type
  ConfigurationError* = object of CatchableError

  TypedInputFile*[ContentType = Unspecified,
                  Format = Unspecified,
                  defaultExt: static string] = distinct string

  # InputFile* = TypedInputFile[Unspecified, Unspecified, ""]
  # TODO temporary work-around, see parseCmdArg
  InputFile* = distinct string

  InputDir* = distinct string
  OutPath* = distinct string
  OutDir* = distinct string
  OutFile* = distinct string

  RestOfCmdLine* = distinct string
  SubCommandArgs* = distinct string

  Flag* = object
    name*: string

  FlagWithValue* = object
    name*: string
    value*: string

  FlagWithOptionalValue* = object
    name*: string
    value*: Option[string]

  Unspecified* = object
  Txt* = object

  SomeDistinctString = InputFile|InputDir|OutPath|OutDir|OutFile

{.push gcsafe, raises: [].}

template `/`*(dir: InputDir|OutDir, path: string): auto =
  string(dir) / path

template `$`*(x: SomeDistinctString): string =
  string(x)

template desc*(v: string) {.pragma.}
  ## Short description displayed in the generated help.
template longDesc*(v: string) {.pragma.}
  ## Extra help text displayed below the option's short description.
template name*(v: string) {.pragma.}
  ## External option name, also used for configuration-file keys and environment variables.
template abbr*(v: string) {.pragma.}
  ## Short option spelling, such as `"v"` for `-v`.
template separator*(v: string) {.pragma.}
  ## Heading or separator printed before this option in the help output.
template defaultValue*(v: untyped) {.pragma.}
  ## Value used when no configuration source supplies this field.
  ## The expression may refer to other fields through `config`.
template defaultValueDesc*(v: string) {.pragma.}
  ## Help text describing the default; does not change the default value.
template envVarValueSep*(v = "") {.pragma.}
  ## Separator for multiple values in an environment variable, such as `","`.
  ## An empty separator treats the whole variable as one value.
template obsolete*(v = "") {.pragma.}
  ## Hide the option from help and warn when it is supplied on the command line.
  ## `v` provides migration advice appended to the warning.
template required* {.pragma.}
  ## Reserved pragma; input requirements currently depend on the field type and default.
template command* {.pragma.}
  ## Treat a case-object discriminator as a subcommand, with options in each branch.
template argument* {.pragma.}
  ## Read this field positionally instead of as a named option.
template hidden* {.pragma.}
  ## Omit the option from help while continuing to accept it.
template ignore* {.pragma.}
  ## Exclude the field from configuration loading and help generation.
template debug* {.pragma.}
  ## Show the option only in extended help requested with `--help=debug`.
template inlineConfiguration* {.pragma.}
  ## Reserved pragma; currently has no effect on configuration loading.
template flatten*(v: untyped) {.pragma.}
  ## Expose nested object fields directly, overriding defaults with named tuple `v`.
template flatten* {.pragma.}
  ## Expose nested object fields directly, without a containing-field prefix.

template implicitlySelectable* {.pragma.}
  ## Reserved for implicit case-branch selection; currently does not activate branches.

{.pop.}
