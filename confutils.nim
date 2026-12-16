# confutils
# Copyright (c) 2018-2026 Status Research & Development GmbH
# Licensed under either of
#  * Apache License, version 2.0, ([LICENSE-APACHE](LICENSE-APACHE))
#  * MIT license ([LICENSE-MIT](LICENSE-MIT))
# at your option.
# This file may not be copied, modified, or distributed except according to
# those terms.

{.push raises: [].}

import
  os,
  std/[enumutils, options, strutils, wordwrap],
  results,
  stew/shims/macros,
  confutils/[defs, cli_parser, config_file, utils]

export
  options, results, defs, config_file

const
  hasSerialization = not defined(nimscript)
  useBufferedOutput = defined(nimscript)
  noColors = useBufferedOutput or defined(confutils_no_colors)
  hasCompletions = not defined(nimscript)
  descPadding = 6
  minNameWidth =  24 - descPadding

when hasSerialization:
  import serialization
  export serialization

when not defined(nimscript):
  import
    terminal,
    confutils/shell_completion

type
  HelpFlag = enum
    hlpDebug

  HelpAppInfo = ref object
    appInvocation: string
    copyrightBanner: string
    hasAbbrs: bool
    hasVersion: bool
    hasDebugOpts: bool
    maxNameLen: int
    terminalWidth: int
    namesWidth: int
    flags: set[HelpFlag]
    defaultValueDescs: seq[string]

  CmdInfo = ref object
    name: string
    desc: string
    opts: seq[OptInfo]

  OptKind = enum
    Discriminator
    CliSwitch
    Arg

  OptFlag = enum
    optHidden
    optDebug
    optObsolete

  OptInfo = ref object
    name, abbr, desc, typename: string
    separator: string
    longDesc: string
    envVarValueSep: string
    idx: int
    flags: set[OptFlag]
    hasDefault: bool
    isBool: bool
    obsoleteMsg: string
    case kind: OptKind
    of Discriminator:
      isCommand: bool
      isImplicitlySelectable: bool
      subCmds: seq[CmdInfo]
      defaultSubCmd: int
    else:
      discard

const
  confutils_description_width {.intdefine.} = 80
  confutils_narrow_terminal_width {.intdefine.} = 36

{.push gcsafe, raises: [].}

func toHelpFlags(s: string): set[HelpFlag] =
  # if adding more flags parse `debug:experimental:etc`
  case s
  of "debug":
    result.incl hlpDebug
  else:
    discard

when defined(nimscript):
  func scriptNameParamIdx: int =
    for i in 1 ..< paramCount():
      var param = paramStr(i)
      if param.len > 0 and param[0] != '-' and param != "e":
        return i

  proc appInvocation: string =
    let scriptNameIdx = scriptNameParamIdx()
    if paramCount() > scriptNameIdx:
      paramStr(scriptNameIdx).splitFile.name
    else:
      ""

  type stderr = object

  template writeLine(T: type stderr, msg: string) =
    echo msg

  proc commandLineParams(): seq[string] =
    for i in scriptNameParamIdx() + 1 .. paramCount():
      result.add paramStr(i)

  # TODO: Why isn't this available in NimScript?
  proc getCurrentExceptionMsg(): string =
    ""

  template terminalWidth: int =
    100000

else:
  template appInvocation: string =
    try:
      getAppFilename().splitFile.name
    except OSError:
      ""

when noColors:
  const
    styleBright = ""
    fgYellow = ""
    fgWhite = ""
    fgGreen = ""
    fgCyan = ""
    fgBlue = ""
    resetStyle = ""

when useBufferedOutput:
  template helpOutput(args: varargs[string]) =
    for arg in args:
      help.add arg

  template errorOutput(args: varargs[string]) =
    helpOutput(args)

  template flushOutput =
    echo help

else:
  template errorOutput(args: varargs[untyped]) =
    try:
      styledWrite stderr, args
    except IOError, ValueError:
      discard

  template helpOutput(args: varargs[untyped]) =
    try:
      styledWrite stdout, args
    except IOError, ValueError:
      discard

  template flushOutput =
    discard

const
  fgSection = fgYellow
  fgDefault = fgWhite
  fgCommand = fgCyan
  fgOption = fgBlue
  fgArg = fgBlue

  # TODO: Start using these:
  # fgValue = fgGreen
  # fgType = fgYellow

template flushOutputAndQuit(exitCode: int) =
  flushOutput
  quit exitCode

func defaultValueDesc(appInfo: HelpAppInfo, optIdx: int): string =
  if optIdx == -1:
    ""
  else:
    appInfo.defaultValueDescs[optIdx]

func helpOptDesc(appInfo: HelpAppInfo): string =
  result = "Show this help message and exit"
  if appInfo.hasDebugOpts:
    result.add ". Available arguments: debug"

func isCliSwitch(opt: OptInfo): bool =
  opt.kind == CliSwitch or
  (opt.kind == Discriminator and opt.isCommand == false)

func isOpt(opt: OptInfo, excl: set[OptFlag]): bool =
  opt.isCliSwitch and excl * opt.flags == {}

func hasOpts(cmd: CmdInfo, excl: set[OptFlag]): bool =
  for opt in cmd.opts:
    if opt.isOpt(excl):
      return true
  false

func hasArgs(cmd: CmdInfo): bool =
  for opt in cmd.opts:
    if opt.kind == Arg:
      return true
  false

iterator args(cmd: CmdInfo): OptInfo =
  for opt in cmd.opts:
    if opt.kind == Arg:
      yield opt

func getSubCmdDiscriminator(cmd: CmdInfo): OptInfo =
  for i in countdown(cmd.opts.len - 1, 0):
    let opt = cmd.opts[i]
    if opt.kind != Arg:
      if opt.kind == Discriminator and opt.isCommand:
        return opt
      else:
        return nil

template hasSubCommands(cmd: CmdInfo): bool =
  getSubCmdDiscriminator(cmd) != nil

iterator subCmds(cmd: CmdInfo): CmdInfo =
  let subCmdDiscriminator = cmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil:
    for cmd in subCmdDiscriminator.subCmds:
      yield cmd

template isSubCommand(cmd: CmdInfo): bool =
  cmd.name.len > 0

iterator helpOptsIt(cmd: CmdInfo, inclCmds: bool, excl: set[OptFlag]): OptInfo =
  var q = @[cmd]
  while q.len > 0:
    let c = q.pop()
    for opt in c.opts:
      if opt.isOpt(excl) or opt.kind == Arg:
        if opt.kind == Discriminator:
          for subCmd in opt.subCmds:
            q.add subCmd
        yield opt
      elif inclCmds and opt.kind == Discriminator and opt.isCommand:
        for subCmd in opt.subCmds:
          q.add subCmd

iterator helpOptsIt(cmds: openArray[CmdInfo], excl: set[OptFlag]): OptInfo =
  for i, cmd in cmds:
    let inclCmds = i == cmds.high
    for opt in helpOptsIt(cmd, inclCmds, excl):
      yield opt

func maxNameLen(cmds: openArray[CmdInfo], excl: set[OptFlag]): int =
  result = 0
  for opt in helpOptsIt(cmds, excl):
    result = max(result, opt.name.len)

func hasAbbrs(cmds: openArray[CmdInfo], excl: set[OptFlag]): bool =
  for opt in helpOptsIt(cmds, excl):
    if opt.abbr.len > 0:
      return true
  false

func hasDebugOpts(cmds: openArray[CmdInfo], excl: set[OptFlag]): bool =
  for opt in helpOptsIt(cmds, excl):
    if optDebug in opt.flags:
      return true
  false

func humaneName(opt: OptInfo): string =
  if opt.name.len > 0: opt.name
  else: opt.abbr

template padding(output: string, desiredWidth: int): string =
  spaces(max(desiredWidth - output.len, 0))

proc writeDesc(help: var string,
               appInfo: HelpAppInfo,
               desc, defaultValue: string) =
  const descSpacing = "  "
  let
    descIndent = (5 + appInfo.namesWidth + descSpacing.len)
    remainingColumns = appInfo.terminalWidth - descIndent
    defaultValSuffix = if defaultValue.len == 0: ""
                       else: " [=" & defaultValue & "]"
    fullDesc = desc & defaultValSuffix & "."

  if remainingColumns < confutils_narrow_terminal_width:
    helpOutput "\p ", wrapWords(fullDesc, appInfo.terminalWidth - 2,
                                newLine = "\p ")
  else:
    let wrappingWidth = min(remainingColumns, confutils_description_width)
    helpOutput descSpacing, wrapWords(fullDesc, wrappingWidth,
                                      newLine = "\p" & spaces(descIndent))

proc writeLongDesc(help: var string,
               appInfo: HelpAppInfo,
               desc: string) =
  let lines = split(desc, {'\n', '\r'})
  for line in lines:
    if line.len > 0:
      helpOutput "\p"
      helpOutput padding("", 5 + appInfo.namesWidth)
      help.writeDesc appInfo, line, ""

proc defaultSubCmdDesc(cmd: CmdInfo): string =
  let subCmdDiscriminator = cmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil:
    for i, subCmd in subCmdDiscriminator.subCmds:
      if i == subCmdDiscriminator.defaultSubCmd:
        return subCmd.desc
  ""

proc describeInvocation(
  help: var string,
  cmd: CmdInfo,
  cmdInvocation: string,
  appInfo: HelpAppInfo,
  excl: set[OptFlag],
  showBuiltIns = false
) =
  helpOutput styleBright, "\p", fgCommand, cmdInvocation

  if cmd.hasOpts(excl) or showBuiltIns:
    helpOutput " [OPTIONS]..."

  let subCmdDiscriminator = cmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil:
    helpOutput " command"

  for arg in cmd.args:
    helpOutput " <", arg.name, ">"

  helpOutput "\p"

  if cmd.desc.len > 0:
    helpOutput "\p", cmd.desc, ".\p"

  let defaultSubCmdDesc = cmd.defaultSubCmdDesc()
  if defaultSubCmdDesc.len > 0:
    helpOutput "\p", defaultSubCmdDesc, ".\p"

  var argsSectionStarted = false

  for arg in cmd.args:
    if arg.desc.len > 0:
      if not argsSectionStarted:
        helpOutput "\p"
        argsSectionStarted = true
      helpOutput " "
      if appInfo.hasAbbrs:
        helpOutput "    "
      let cliArg = "<" & arg.name & ">"
      helpOutput fgArg, styleBright, cliArg
      helpOutput padding(cliArg, appInfo.namesWidth)
      help.writeDesc appInfo, arg.desc, appInfo.defaultValueDesc(arg.idx)
      help.writeLongDesc appInfo, arg.longDesc
      helpOutput "\p"

type
  OptionsType = enum
    normalOpts
    defaultCmdOpts
    conditionalOpts

proc describeOptionsList(
  help: var string,
  opts: openArray[OptInfo],
  appInfo: HelpAppInfo,
  excl: set[OptFlag]
) =
  for opt in opts:
    if not opt.isOpt(excl):
      continue

    if opt.separator.len > 0:
      helpOutput opt.separator
      helpOutput "\p"

    # Indent all command-line switches
    helpOutput " "

    if opt.abbr.len > 0:
      helpOutput fgOption, styleBright, "-", opt.abbr, ", "
    elif appInfo.hasAbbrs:
      # Add additional indentatition, so all names are aligned
      helpOutput "    "

    if opt.name.len > 0:
      let switch = "--" & opt.name
      helpOutput fgOption, styleBright,
                  switch, padding(switch, appInfo.namesWidth)
    else:
      helpOutput spaces(2 + appInfo.namesWidth)

    if opt.desc.len > 0:
      help.writeDesc appInfo,
                      opt.desc.replace("%t", opt.typename),
                      appInfo.defaultValueDesc(opt.idx)
      help.writeLongDesc appInfo, opt.longDesc

    helpOutput "\p"

proc describeOptions(
  help: var string,
  cmds: openArray[CmdInfo],
  cmdInvocation: string,
  appInfo: HelpAppInfo,
  excl: set[OptFlag],
  optionsType = normalOpts,
  showBuiltIns = false
) =
  if cmds.len == 0:
    return

  var hasOpts = false
  for c in cmds:
    if c.hasOpts(excl):
      hasOpts = true

  if hasOpts or showBuiltIns:
    case optionsType
    of normalOpts:
      helpOutput "\pThe following options are available:\p\p"
    of conditionalOpts:
      helpOutput ", the following additional options are available:\p\p"
    of defaultCmdOpts:
      discard

    if showBuiltIns:
      let helpOpt = OptInfo(
        kind: CliSwitch,
        name: "help",
        desc: helpOptDesc(appInfo),
        idx: -1
      )
      describeOptionsList(help, [helpOpt], appInfo, excl)
      if appInfo.hasVersion:
        let versionOpt = OptInfo(
          kind: CliSwitch,
          name: "version",
          desc: "Show program's version and exit",
          idx: -1
        )
        describeOptionsList(help, [versionOpt], appInfo, excl)

    for c in cmds:
      describeOptionsList(help, c.opts, appInfo, excl)

    for c in cmds:
      for opt in c.opts:
        if opt.isOpt(excl) and opt.kind == Discriminator:
          for i, subCmd in opt.subCmds:
            if not subCmd.hasOpts(excl):
              continue

            helpOutput "\pWhen ", styleBright, fgBlue, opt.humaneName, resetStyle, " = ", fgGreen, subCmd.name

            if i == opt.defaultSubCmd:
              helpOutput " (default)"
            help.describeOptions [subCmd], cmdInvocation, appInfo, excl, conditionalOpts

  let cmd = cmds[^1]
  let subCmdDiscriminator = cmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil:
    let defaultCmdIdx = subCmdDiscriminator.defaultSubCmd
    if defaultCmdIdx != -1:
      let defaultCmd = subCmdDiscriminator.subCmds[defaultCmdIdx]
      help.describeOptions [defaultCmd], cmdInvocation, appInfo, excl, defaultCmdOpts

    helpOutput fgSection, "\pAvailable sub-commands:\p"

    for i, subCmd in subCmdDiscriminator.subCmds:
      if i != subCmdDiscriminator.defaultSubCmd:
        let subCmdInvocation = cmdInvocation & " " & subCmd.name
        help.describeInvocation subCmd, subCmdInvocation, appInfo, excl
        help.describeOptions [subCmd], subCmdInvocation, appInfo, excl

proc showHelp(help: var string,
              appInfo: HelpAppInfo,
              activeCmds: openArray[CmdInfo]) =
  if appInfo.copyrightBanner.len > 0:
    helpOutput appInfo.copyrightBanner, "\p\p"

  let cmd = activeCmds[^1]

  var excl = {optHidden, optObsolete}
  if hlpDebug notin appInfo.flags:
    excl.incl optDebug

  appInfo.maxNameLen = maxNameLen(activeCmds, excl)
  appInfo.hasAbbrs = hasAbbrs(activeCmds, excl)
  appInfo.hasDebugOpts = hasDebugOpts(activeCmds, excl - {optDebug})
  let termWidth =
    try:
      terminalWidth()
    except ValueError:
      int.high  # https://github.com/nim-lang/Nim/pull/21968
  if appInfo.terminalWidth == 0:
    appInfo.terminalWidth = termWidth
  appInfo.namesWidth = min(minNameWidth, appInfo.maxNameLen) + descPadding

  var cmdInvocation = appInfo.appInvocation
  for i in 1 ..< activeCmds.len:
    cmdInvocation.add " "
    cmdInvocation.add activeCmds[i].name

  # Write out the app or script name
  helpOutput fgSection, "Usage: \p"
  help.describeInvocation cmd, cmdInvocation, appInfo, excl, showBuiltIns = true
  help.describeOptions activeCmds, cmdInvocation, appInfo, excl, showBuiltIns = true
  helpOutput "\p"

  flushOutputAndQuit QuitSuccess

func getNextArgIdx(cmd: CmdInfo, consumedArgIdx: int): int =
  for i in 0 ..< cmd.opts.len:
    if cmd.opts[i].kind == Arg and cmd.opts[i].idx > consumedArgIdx:
      return cmd.opts[i].idx

  -1

proc noMoreArgsError(cmd: CmdInfo): string {.raises: [].} =
  result =
    if cmd.isSubCommand:
      "The command '" & cmd.name & "'"
    else:
      appInvocation()
  result.add " does not accept"
  if cmd.hasArgs: result.add " additional"
  result.add " arguments"

func findOpt(opts: openArray[OptInfo], name: string): OptInfo =
  for opt in opts:
    if cmpIgnoreStyle(opt.name, name) == 0 or
       cmpIgnoreStyle(opt.abbr, name) == 0:
      return opt

func findOpt(activeCmds: openArray[CmdInfo], name: string): OptInfo =
  for i in countdown(activeCmds.len - 1, 0):
    let found = findOpt(activeCmds[i].opts, name)
    if found != nil: return found

func findCmd(cmds: openArray[CmdInfo], name: string): CmdInfo =
  for cmd in cmds:
    if cmpIgnoreStyle(cmd.name, name) == 0:
      return cmd

func findSubCmd(cmd: CmdInfo, name: string): CmdInfo =
  let subCmdDiscriminator = cmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil:
    let cmd = findCmd(subCmdDiscriminator.subCmds, name)
    if cmd != nil: return cmd

  return nil

func startsWithIgnoreStyle(s: string, prefix: string): bool =
  # Similar in spirit to cmpIgnoreStyle, but compare only the prefix.
  var i = 0
  var j = 0

  while true:
    # Skip any underscore
    while i < s.len and s[i] == '_': inc i
    while j < prefix.len and prefix[j] == '_': inc j

    if j == prefix.len:
      # The whole prefix matches
      return true
    elif i == s.len:
      # We've reached the end of `s` without matching the prefix
      return false
    elif toLowerAscii(s[i]) != toLowerAscii(prefix[j]):
      return false

    inc i
    inc j

when defined(debugCmdTree):
  proc printCmdTree(cmd: CmdInfo, indent = 0) =
    let blanks = spaces(indent)
    echo blanks, "> ", cmd.name

    for opt in cmd.opts:
      if opt.kind == Discriminator:
        for subcmd in opt.subCmds:
          printCmdTree(subcmd, indent + 2)
      else:
        echo blanks, "  - ", opt.name, ": ", opt.typename

else:
  template printCmdTree(cmd: CmdInfo) = discard

# TODO remove the overloads here to get better "missing overload" error message
proc parseCmdArg*(T: type InputDir, p: string): T {.raises: [ValueError].} =
  ## Parses an existing directory path; raises `ValueError` if it does not exist.
  if not dirExists(p):
    raise newException(ValueError, "Directory doesn't exist")

  T(p)

proc parseCmdArg*(T: type InputFile, p: string): T {.raises: [ValueError].} =
  ## Parses an existing file path. Outside NimScript, also checks that the file
  ## can be opened for reading. Raises `ValueError` if either check fails.
  # TODO this is needed only because InputFile cannot be made
  # an alias of TypedInputFile at the moment, because of a generics
  # caching issue
  if not fileExists(p):
    raise newException(ValueError, "File doesn't exist")

  when not defined(nimscript):
    try:
      let f = system.open(p, fmRead)
      close f
    except IOError:
      raise newException(ValueError, "File not accessible")

  T(p)

proc parseCmdArg*(
    T: type TypedInputFile, p: string): T {.raises: [ValueError].} =
  ## Parses a file path, adding `T.defaultExt` if the path has no extension.
  ## Checks existence and, outside NimScript, readability; raises `ValueError`
  ## on failure. This does not decode the file's contents; use `load` for that.
  var path = p
  when T.defaultExt.len > 0:
    path = path.addFileExt(T.defaultExt)

  if not fileExists(path):
    raise newException(ValueError, "File doesn't exist")

  when not defined(nimscript):
    try:
      let f = system.open(path, fmRead)
      close f
    except IOError:
      raise newException(ValueError, "File not accessible")

  T(path)

func parseCmdArg*(T: type[OutDir|OutFile|OutPath], p: string): T =
  ## Wraps an output path without checking existence or creating files or directories.
  T(p)

proc parseCmdArg*[T](_: type Opt[T], s: string): Opt[T] {.raises: [ValueError].} =
  ## Parses `s` as `T` and wraps the value in `Opt.some`.
  ## Propagates `ValueError` from the underlying parser.
  Opt.some(parseCmdArg(T, s))

proc parseCmdArg*[T](
    _: type Option[T], s: string): Option[T] {.raises: [ValueError].} =
  ## Parses `s` as `T` and wraps the value in `some`.
  ## Propagates `ValueError` from the underlying parser.
  some(parseCmdArg(T, s))

template parseCmdArg*(T: type string, s: string): string =
  ## Returns the input string unchanged.
  ## To support a custom field type, define a `parseCmdArg` overload returning
  ## that type and raising `ValueError` for invalid input. Make the overload
  ## visible where `load` is called; command-line and environment values use it.
  ## Configuration files use the format's serialization hooks instead.
  s

func parseCmdArg*(
    T: type SomeSignedInt, s: string): T {.raises: [ValueError].} =
  ## Parses a signed decimal integer, checking the bounds of `T`.
  ## Raises `ValueError` for invalid syntax or an out-of-range value.
  let res = parseBiggestInt(s)
  if res > T.high:
    raise newException(ValueError, s & " exceeds max value of " & $T.high)
  if res < T.low:
    raise newException(ValueError, s & " exceeds min value of " & $T.low)
  T(res)

func parseCmdArg*(
    T: type SomeUnsignedInt, s: string): T {.raises: [ValueError].} =
  ## Parses an unsigned decimal integer, checking the upper bound of `T`.
  ## Raises `ValueError` for invalid syntax or an out-of-range value.
  let res = parseBiggestUInt(s)
  if res > T.high:
    raise newException(ValueError, s & " exceeds max value of " & $T.high)
  T(res)

func parseCmdArg*(T: type SomeFloat, p: string): T {.raises: [ValueError].} =
  ## Parses a floating-point value using `parseFloat`.
  ## Raises `ValueError` for invalid syntax.
  parseFloat(p)

func parseCmdArg*(T: type bool, p: string): T {.raises: [ValueError].} =
  ## Parses on/off, yes/no, y/n, true/false, or 1/0, ignoring case and underscores.
  ## An empty string means `true`, allowing switches without an explicit value.
  ## Raises `ValueError` for unsupported values.
  try:
    p.len == 0 or parseBool(p)
  except CatchableError:
    raise newException(ValueError, "'" & p & "' is not a valid boolean value. Supported values are on/off, yes/no, true/false or 1/0")

func parseEnumNormalized[T: enum](s: string): T {.raises: [ValueError].} =
  # Note: In Nim 1.6 `parseEnum` normalizes the string except for the first
  # character. Nim 1.2 would normalize for all characters. In config options
  # the latter behaviour is required so this custom function is needed.
  genEnumCaseStmt(T, s, default = nil, ord(low(T)), ord(high(T)), normalize)

func parseCmdArg*(T: type enum, s: string): T {.raises: [ValueError].} =
  ## Parses an enum's string representation, ignoring case and underscores,
  ## including in the first character. Raises `ValueError` for unknown values.
  parseEnumNormalized[T](s)

proc parseCmdArgAux(T: type, s: string): T {.raises: [ValueError].} =
  # The parseCmdArg procs are allowed to raise only `ValueError`.
  # If you have provided your own specializations, please handle
  # all other exception types.
  mixin parseCmdArg
  try:
    parseCmdArg(T, s)
  except CatchableError as exc:
    raise newException(ValueError, exc.msg)

func completeCmdArg*(T: type enum, val: string): seq[string] =
  ## Returns enum string representations starting with `val`, ignoring case
  ## and underscores. An empty prefix returns all members.
  for e in items(T):
    let as_str = $e
    if startsWithIgnoreStyle(as_str, val):
      result.add($e)

func completeCmdArg*(T: type SomeNumber, val: string): seq[string] =
  ## Returns no completion suggestions for numeric values.
  @[]

func completeCmdArg*(T: type bool, val: string): seq[string] =
  ## Returns no completion suggestions for boolean values.
  @[]

func completeCmdArg*(T: type string, val: string): seq[string] =
  ## Returns no completion suggestions for unrestricted strings.
  ## To suggest values for a custom type, define a `completeCmdArg` overload
  ## returning candidates for the prefix `val`, visible where `load` is called.
  @[]

proc completeCmdArg*(T: type[InputFile|TypedInputFile|InputDir|OutFile|OutDir|OutPath],
                     val: string): seq[string] =
  ## Suggests shell-escaped filesystem paths matching `val` case-sensitively.
  ## Directory types suggest only directories; file types also suggest
  ## directories so completion can continue inside them. Directory suggestions
  ## end with a path separator. Dotfiles appear only for a dot-prefixed name.
  ## Expands a leading tilde in the directory component. Ignores filesystem
  ## errors and returns no suggestions in NimScript.
  when not defined(nimscript):
    let (dir, name, ext) = splitFile(val)
    let tail = name & ext
    # Expand the directory component for the directory walker routine
    let dir_path = if dir == "": "." else: expandTilde(dir)
    # Dotfiles are hidden unless the user entered a dot as prefix
    let show_dotfiles = len(name) > 0 and name[0] == '.'

    try:
      for kind, path in walkDir(dir_path, relative=true):
        if not show_dotfiles and path[0] == '.':
          continue

        # Do not show files if asked for directories, on the other hand we must show
        # directories even if a file is requested to allow the user to select a file
        # inside those
        if type(T) is (InputDir or OutDir) and kind notin {pcDir, pcLinkToDir}:
          continue

        # Note, no normalization is needed here
        if path.startsWith(tail):
          var match = dir_path / path
          # Add a trailing slash so that completions can be chained
          if kind in {pcDir, pcLinkToDir}:
            match &= DirSep

          result.add(shellPathEscape(match))
    except OSError:
      discard

func completeCmdArg*[T](_: type seq[T], val: string): seq[string] =
  ## Returns no completion suggestions for sequence fields.
  @[]

proc completeCmdArg*[T](_: type Opt[T], val: string): seq[string] =
  ## Delegates completion to the hook for the wrapped type `T`.
  mixin completeCmdArg
  return completeCmdArg(type(T), val)

proc completeCmdArg*[T](_: type Option[T], val: string): seq[string] =
  ## Delegates completion to the hook for the wrapped type `T`.
  mixin completeCmdArg
  return completeCmdArg(type(T), val)

proc completeCmdArgAux(T: type, val: string): seq[string] =
  mixin completeCmdArg
  return completeCmdArg(T, val)

template setField[T](loc: var T, val: Opt[string], defaultVal: untyped): untyped =
  type FieldType = type(loc)
  loc = if val.isSome:
    parseCmdArgAux(FieldType, val.get)
  else:
    FieldType(defaultVal)

template setField[T](loc: var seq[T], val: Opt[string], defaultVal: untyped): untyped =
  type FieldType = type(loc)
  if val.isSome:
    loc.add parseCmdArgAux(type(loc[0]), val.get)
  else:
    loc = FieldType(defaultVal)

func makeDefaultValue*(T: type): T =
  ## Returns `default(T)`, used when a field has no `defaultValue` pragma
  ## and its type does not require input.
  default(T)

func requiresInput*(T: type): bool =
  ## Whether a field of type `T` needs a supplied value in the absence of a
  ## declared default. Returns `false` for sequences, `Opt`, `Option`, and `bool`.
  not ((T is seq) or (T is Opt) or (T is Option) or (T is bool))

func acceptsMultipleValues*(T: type): bool =
  ## Whether repeated values accumulate in a field. Returns `true` for sequences;
  ## a positional sequence consumes all remaining positional arguments.
  T is seq

when defined(nimscript):
  template warnOutput(args: varargs[string]) =
    writeLine(stderr, "Warning: " & join(@args))
else:
  template warnOutput(args: varargs[untyped]) =
    errorOutput(styleBright, fgYellow, "Warning: ", resetStyle, args)
    errorOutput("\p")

proc obsoleteCmdOpt(T: type, opt, msg: string) =
  if msg.len > 0:
    warnOutput(msg, "; ", opt, " is deprecated")
  else:
    warnOutput(opt, " is deprecated")

proc obsoleteCmdOptAux(T: type, opt, msg: string) =
  mixin obsoleteCmdOpt
  obsoleteCmdOpt(T, opt, msg)

template debugMacroResult(macroName: string) {.dirty.} =
  when defined(debugMacros) or defined(debugConfutils):
    echo "\n-------- ", macroName, " ----------------------"
    echo result.repr

type
  ConfFieldDescRef = ref ConfFieldDesc
  ConfFieldDesc = object
    field: FieldDescription
    parent: ConfFieldDescRef

proc newConfFieldDesc(
  field: FieldDescription, parent: ConfFieldDescRef
): ConfFieldDescRef =
  ConfFieldDescRef(field: field, parent: parent)

func caseBranchField(cf: ConfFieldDesc): FieldDescription =
  if cf.field.caseField != nil or cf.parent == nil:
    cf.field
  else:
    caseBranchField(cf.parent[])

func validateFlattenOptions(
    field: FieldDescription, children: openArray[ConfFieldDesc]) =
  ## Validate flatten tuple options exist
  doAssert field.hasPragma"flatten"
  let ftn = field.readPragmaValue"flatten"
  if ftn != nil and ftn.kind == nnkTupleConstr:
    if ftn.len > 0 and ftn[0].kind != nnkExprColonExpr:
      error "invalid flatten options, expected tuple of (k: v)", ftn
    var found = newSeq[NimNode]()
    for cf in children:
      for x in ftn:
        if eqIdent(x[0], cf.field.name):
          found.add x[0]
    for x in ftn:
      if x[0] notin found:
        error "invalid flatten option: " & $x[0], ftn

func confFields(
    typ: NimNode, parent: ConfFieldDescRef = nil): seq[ConfFieldDesc] =
  result = newSeq[ConfFieldDesc]()
  for field in recordFields(typ):
    if field.hasPragma"flatten":
      let firstChildIdx = result.len
      for cf in confFields(field.typ, newConfFieldDesc(field, parent)):
        result.add cf
      validateFlattenOptions(field, toOpenArray(result, firstChildIdx, result.len-1))
    else:
      result.add ConfFieldDesc(field: field, parent: parent)

proc genFieldDotExpr(cf: ConfFieldDesc): NimNode =
  if cf.parent != nil:
    dotExpr(genFieldDotExpr(cf.parent[]), cf.field.name)
  else:
    cf.field.name

proc fullFieldName(cf: ConfFieldDesc): string =
  if cf.parent != nil:
    $fullFieldName(cf.parent[]) & "Dot" & $cf.field.name
  else:
    $cf.field.name

func fieldCaseFieldFullName(cf: ConfFieldDesc): string =
  if cf.field.caseField != nil:
    if cf.parent != nil:
      fullFieldName(cf.parent[]) & "Dot" & $cf.field.caseFieldName
    else:
      $cf.field.caseFieldName
  else:
    doAssert cf.parent != nil, "caseField not found"
    fieldCaseFieldFullName(cf.parent[])

func flattenDefaultValue(
    field: FieldDescription, parent: ConfFieldDescRef): NimNode =
  if parent == nil:
    return nil
  let ancestorVal = flattenDefaultValue(field, parent[].parent)
  if ancestorVal != nil:
    return ancestorVal
  let ftn = parent[].field.readPragmaValue"flatten"
  if ftn == nil:
    return nil
  case ftn.kind
  of nnkSym: nil
  of nnkTupleConstr:
    var ret: NimNode = nil
    for x in ftn:
      if eqIdent(x[0], field.name):
        ret = x[1]
    ret
  else:
    error "Bad flatten pragma", ftn
    nil

proc readDefaultValueOverride(cf: ConfFieldDesc): NimNode =
  flattenDefaultValue(cf.field, cf.parent)

func readDefaultValue(cf: ConfFieldDesc): NimNode =
  let defaultValue = cf.readDefaultValueOverride()
  if defaultValue != nil:
    return defaultValue
  cf.field.readPragmaValue"defaultValue"

proc generateFieldSetters(RecordType: NimNode): NimNode =
  let makeDefaultValue = bindSym"makeDefaultValue"

  result = newTree(nnkStmtListExpr)
  var settersArray = newTree(nnkBracket)

  for cf in confFields(RecordType):
    let field = cf.field
    var
      setterName = ident(cf.fullFieldName() & "Setter")
      fieldName = field.name
      namePragma = field.readPragmaValue"name"
      paramName =
        if namePragma != nil:
          namePragma
        else:
          fieldName
      configVar = ident "config"
      configField = dotExpr(configVar, genFieldDotExpr(cf))
      defaultValue = cf.readDefaultValue()
      completerName = ident(cf.fullFieldName() & "Complete")
      isFieldDiscriminator = newLit field.isDiscriminator
      defaultValueDesc = field.readPragmaValue"defaultValueDesc"
      defaultValueHelp =
        if defaultValueDesc != nil:
          defaultValueDesc
        elif defaultValue != nil:
          defaultValue
        else:
          newLit("")
      defaultValueHelpRepr =
        if defaultValueDesc == nil and defaultValue != nil:
          newLit(repr defaultValue)
        else:
          newLit("")
      defaultValueHelpName = ident(cf.fullFieldName() & "DefaultValueHelp")

    if defaultValue == nil:
      defaultValue = newCall(makeDefaultValue, newTree(nnkTypeOfExpr, configField))

    # TODO: This shouldn't be necessary. The type symbol returned from Nim should
    # be typed as a tyTypeDesc[tyString] instead of just `tyString`. To be filed.
    var fixedFieldType = newTree(nnkTypeOfExpr, field.typ)

    settersArray.add newTree(nnkTupleConstr,
                             newLit($paramName),
                             setterName,
                             completerName,
                             newCall(bindSym"requiresInput", fixedFieldType),
                             newCall(bindSym"acceptsMultipleValues", fixedFieldType),
                             defaultValueHelpName)

    result.add quote do:
      {.push hint[XCannotRaiseY]: off.}

    result.add quote do:
      proc `completerName`(val: string): seq[string] {.
        nimcall
        gcsafe
        sideEffect
        raises: []
      .} =
        return completeCmdArgAux(`fixedFieldType`, val)

      proc `setterName`(`configVar`: var `RecordType`, val: Opt[string]) {.
        nimcall
        gcsafe
        sideEffect
        raises: [ValueError]
      .} =
        # This works as long as the object is fresh (i.e: `default(theObj)`)
        # and the fields are processed in order.
        # See https://github.com/status-im/nim-confutils/pull/117
        # for a general solution.
        when `isFieldDiscriminator`:
          {.cast(uncheckedAssign).}:
            setField(`configField`, val, `defaultValue`)
        else:
          setField(`configField`, val, `defaultValue`)

      proc `defaultValueHelpName`(): string {.
        nimcall
        gcsafe
        sideEffect
        raises: []
      .} =
        # defaultValue can be `config.otherField` which won't compile
        # `$` may not be defined for this type
        when compiles($`defaultValueHelp`):
          when typeof($`defaultValueHelp`) is string:
            $`defaultValueHelp`
          else:
            `defaultValueHelpRepr`
        else:
          `defaultValueHelpRepr`

    result.add quote do:
      {.pop.}

  result.add settersArray
  debugMacroResult "Field Setters"

func checkDuplicate(cmd: CmdInfo, opt: OptInfo, fieldName: NimNode) =
  if opt.kind == Discriminator and opt.isCommand:
    return
  for x in cmd.opts:
    if opt.name == x.name:
      error "duplicate name detected: " & opt.name, fieldName
    if opt.abbr.len > 0 and opt.abbr == x.abbr:
      error "duplicate abbr detected: " & opt.abbr, fieldName

func validPath(path: var seq[CmdInfo], parent, node: CmdInfo): bool =
  for x in parent.opts:
    if x.kind != Discriminator: continue
    for y in x.subCmds:
      if y == node:
        path.add y
        return true
      if validPath(path, y, node):
        path.add y
        return true
  false

func findPath(parent, node: CmdInfo): seq[CmdInfo] =
  # find valid path from parent to node
  result = newSeq[CmdInfo]()
  doAssert validPath(result, parent, node)
  result.add parent

func branchSubCmds(
  discriminator: OptInfo, ordinals: seq[int64], values: NimNode
): seq[CmdInfo] =
  var subCmds: seq[CmdInfo]
  for i, ordinal in ordinals:
    if values.containsOrdinal(ordinal):
      subCmds.add discriminator.subCmds[i]
  subCmds

func readPragmaFlags(field: FieldDescription): set[OptFlag] =
  result = {}
  if field.hasPragma("hidden"):
    result.incl optHidden
  if field.hasPragma("debug"):
    result.incl optDebug
  if field.hasPragma"obsolete":
    result.incl optObsolete

func cmdInfoFromType(T: NimNode): CmdInfo =
  result = CmdInfo()

  var
    discriminatorFields = newSeq[(string, OptInfo, seq[int64])]()
    fieldIdx = 0

  for cf in confFields(T):
    let
      field = cf.field
      isImplicitlySelectable = field.hasPragma"implicitlySelectable"
      defaultValue = cf.readDefaultValue()
      obsoleteMsg = field.readPragmaValue"obsolete"
      separator = field.readPragmaValue"separator"
      longDesc = field.readPragmaValue"longDesc"
      envVarValueSep = field.readPragmaValue"envVarValueSep"
      abbr = field.readPragmaValue"abbr"
      name = field.readPragmaValue"name"
      desc = field.readPragmaValue"desc"
      optKind = if field.isDiscriminator: Discriminator
                elif field.hasPragma("argument"): Arg
                else: CliSwitch
      optFlags = field.readPragmaFlags()

    var opt = OptInfo(kind: optKind,
                      idx: fieldIdx,
                      name: $field.name,
                      flags: optFlags,
                      hasDefault: defaultValue != nil,
                      isBool: sameType(field.typ, bindSym"bool"),
                      typename: field.typ.repr)

    if desc != nil: opt.desc = desc.strVal
    if name != nil: opt.name = name.strVal
    if abbr != nil: opt.abbr = abbr.strVal
    if separator != nil: opt.separator = separator.strVal
    if longDesc != nil: opt.longDesc = longDesc.strVal
    if envVarValueSep != nil: opt.envVarValueSep = envVarValueSep.strVal
    if obsoleteMsg != nil: opt.obsoleteMsg = obsoleteMsg.strVal

    inc fieldIdx

    if field.isDiscriminator:
      opt.isImplicitlySelectable = isImplicitlySelectable
      opt.isCommand = field.hasPragma"command"
      opt.defaultSubCmd = -1

      var ordinals: seq[int64]
      for i, enumField in field.typ.enumFields:
        let
          name = $enumField.name
          desc = if enumField.strValue != name: enumField.strValue else: ""
        if defaultValue != nil and eqIdent(name, shortEnumName(defaultValue)):
          opt.defaultSubCmd = i
        opt.subCmds.add CmdInfo(name: name, desc: desc)
        ordinals.add enumField.ordinal

      if defaultValue != nil and opt.defaultSubCmd == -1:
        error "The default value is not a valid enum value", defaultValue

      discriminatorFields.add (cf.fullFieldName(), opt, ordinals)

    let branchField = cf.caseBranchField()
    if branchField.caseField != nil:
      let fieldName = cf.fieldCaseFieldFullName()
      var
        discriminator: OptInfo
        ordinals: seq[int64]
      for (name, opt, optOrdinals) in discriminatorFields:
        if fieldName == name:
          discriminator = opt
          ordinals = optOrdinals

      if discriminator == nil:
        error "Unable to find " & $branchField.caseFieldName

      if branchField.caseBranch.kind == nnkElse:
        error "Sub-command parameters cannot appear in an else branch. " &
              "Please specify the sub-command branch precisely",
              branchField.caseBranch[0]

      # support multiple subcommands in the same branch; skip branch body
      for cmd in discriminator.branchSubCmds(
          ordinals, branchField.caseBranchValues):
        # we respect subcommand hierarchy when looking for duplicate
        let path = findPath(result, cmd)
        for n in path:
          checkDuplicate(n, opt, field.name)

        # the reason we check for `ignore` pragma here and not using `continue` statement
        # is we do respect option hierarchy of subcommands
        if not field.hasPragma("ignore"):
          cmd.opts.add opt

    else:
      checkDuplicate(result, opt, field.name)

      if not field.hasPragma("ignore"):
        result.opts.add opt

macro configurationRtti(RecordType: type): untyped =
  let
    cmdInfo = cmdInfoFromType RecordType
    fieldSetters = generateFieldSetters RecordType

  result = newTree(nnkPar, newLitFixed cmdInfo, fieldSetters)

  debugMacroResult "configurationRtti"

when hasSerialization:
  template addConfigFileImpl(
      secondarySources: auto,
      Format: type SerializationFormat,
      path: InputFile,
      params: varargs[untyped]
  ): untyped =
    try:
      secondarySources.data.add loadFile(
        Format, string path, typeof(secondarySources.data[0]), params
      )
    except SerializationError as err:
      raise newException(ConfigurationError, err.formatMsg(string path), err)
    except IOError as err:
      raise newException(ConfigurationError,
        "Failed to read config file at '" & string(path) & "': " & err.msg)

  template addConfigFileWithParams*(
      secondarySources: auto,
      Format: type SerializationFormat,
      path: InputFile,
      params: varargs[untyped]
  ): untyped =
    ## Reads and registers a configuration file, forwarding `params` to the
    ## format's `loadFile` reader. Use inside a `load` secondary-sources callback.
    ## Raises `ConfigurationError` for file or deserialization failures.
    addConfigFileImpl(secondarySources, Format, path, params)

  proc addConfigFile*(
      secondarySources: auto,
      Format: type SerializationFormat,
      path: InputFile
  ) {.raises: [ConfigurationError].} =
    ## Reads `path` using `Format` and registers its values as a secondary source.
    ## Call from the `secondarySources` callback passed to `load`. Earlier
    ## registered sources take priority over later ones; command-line and
    ## environment values take priority over all secondary sources.
    ## Raises `ConfigurationError` for file or deserialization failures.
    addConfigFileImpl(secondarySources, Format, path)

  template addConfigFileContentImpl(
      secondarySources: auto,
      Format: type SerializationFormat,
      content: string,
      params: varargs[untyped]
  ): untyped =
    try:
      secondarySources.data.add decode(
        Format, content, typeof(secondarySources.data[0]), params
      )
    except SerializationError as err:
      raise newException(ConfigurationError, err.formatMsg("<content>"), err)
    except IOError:
      raiseAssert "This should not be possible"

  template addConfigFileContentWithParams*(
      secondarySources: auto,
      Format: type SerializationFormat,
      content: string,
      params: varargs[untyped]
  ): untyped =
    ## Decodes and registers configuration text, forwarding `params` to the
    ## format's `decode` reader. Use inside a `load` secondary-sources callback.
    ## Raises `ConfigurationError` for deserialization failures.
    addConfigFileContentImpl(secondarySources, Format, content, params)

  proc addConfigFileContent*(
      secondarySources: auto,
      Format: type SerializationFormat,
      content: string
  ) {.raises: [ConfigurationError].} =
    ## Decodes `content` using `Format` and registers it as a secondary source,
    ## with the same priority rules as `addConfigFile`.
    ## Raises `ConfigurationError` for deserialization failures.
    addConfigFileContentImpl(secondarySources, Format, content)

func constructEnvKey*(prefix: string, key: string): string {.raises: [].} =
  ## Joins `prefix` and `key` with an underscore, uppercases ASCII letters,
  ## and replaces dashes and spaces with underscores.
  ## For example, `constructEnvKey("my-app", "log-level")` is `MY_APP_LOG_LEVEL`.
  ## An empty prefix still contributes the joining underscore.
  (prefix & "_" & key).toUpperAscii.multiReplace(("-", "_"), (" ", "_"))

# On Posix there is no portable way to get the command
# line from a DLL and thus the proc isn't defined in this environment.
# See https://nim-lang.org/docs/os.html#commandLineParams
when not declared(commandLineParams):
  proc commandLineParams(): seq[string] = discard

proc loadImpl[C, SecondarySources](
    Configuration: typedesc[C],
    cmdLine = commandLineParams(),
    version = "",
    copyrightBanner = "",
    printUsage = true,
    quitOnFailure = true,
    ignoreUnknown = false,
    secondarySourcesRef: ref SecondarySources,
    secondarySources: proc (
        config: Configuration, sources: ref SecondarySources
    ) {.gcsafe, raises: [ConfigurationError].} = nil,
    envVarsPrefix = appInvocation(),
    termWidth = 0,
    onLoaded: proc (
        config: var Configuration
    ) {.gcsafe, raises: [ConfigurationError].} = nil,
): Configuration {.raises: [ConfigurationError].} =
  ## Loads a program configuration by parsing command-line arguments
  ## and a standard set of config files that can specify:
  ##
  ##  - working directory settings
  ##  - user settings
  ##  - system-wide setttings
  ##
  ##  Supports multiple config files format (INI/TOML, YAML, JSON).

  # This is an initial naive implementation that will be improved
  # over time.
  let (rootCmd, fieldSetters) = configurationRtti(Configuration)
  var fieldCounters: array[fieldSetters.len, int]

  printCmdTree rootCmd

  var activeCmds = @[rootCmd]
  template lastCmd: auto = activeCmds[^1]
  var nextArgIdx = lastCmd.getNextArgIdx(-1)

  var help = ""

  proc suggestCallingHelp =
    errorOutput "Try ", fgCommand, appInvocation() & " --help"
    errorOutput " for more information.\p"
    flushOutputAndQuit QuitFailure

  template fail(args: varargs[untyped]): untyped =
    if quitOnFailure:
      errorOutput args
      errorOutput "\p"
      suggestCallingHelp()
    else:
      # TODO: populate this string
      raise newException(ConfigurationError, "")

  template applySetter(
      conf: Configuration, setterIdx: int, cmdLineVal: string): untyped =
    when defined(nimHasWarnBareExcept):
      {.push warning[BareExcept]:off.}

    try:
      fieldSetters[setterIdx][1](conf, Opt.some(cmdLineVal))
      inc fieldCounters[setterIdx]
    except:
      fail("Error while processing the ",
           fgOption, fieldSetters[setterIdx][0],
           "=", cmdLineVal, resetStyle, " parameter: ",
           getCurrentExceptionMsg())

    when defined(nimHasWarnBareExcept):
      {.pop.}

  when hasCompletions:
    template getArgCompletions(opt: OptInfo, prefix: string): seq[string] =
      fieldSetters[opt.idx][2](prefix)

  template required(opt: OptInfo): bool =
    fieldSetters[opt.idx][3] and not opt.hasDefault

  template activateCmd(
      conf: Configuration, discriminator: OptInfo, activatedCmd: CmdInfo) =
    let cmd = activatedCmd
    conf.applySetter(discriminator.idx, if cmd.desc.len > 0: cmd.desc
                                        else: cmd.name)
    activeCmds.add cmd
    nextArgIdx = cmd.getNextArgIdx(-1)

  when hasCompletions:
    type
      ArgKindFilter = enum
        argName
        argAbbr

    proc showMatchingOptions(cmd: CmdInfo, prefix: string, filterKind: set[ArgKindFilter]) =
      var matchingOptions: seq[OptInfo]

      if len(prefix) > 0:
        # Filter the options according to the input prefix
        for opt in cmd.opts:
          if argName in filterKind and len(opt.name) > 0:
            if startsWithIgnoreStyle(opt.name, prefix):
              matchingOptions.add(opt)
          if argAbbr in filterKind and len(opt.abbr) > 0:
            if startsWithIgnoreStyle(opt.abbr, prefix):
              matchingOptions.add(opt)
      else:
        matchingOptions = cmd.opts

      for opt in matchingOptions:
        # The trailing '=' means the switch accepts an argument
        let trailing = if opt.isBool: "" else: "="

        if argName in filterKind and len(opt.name) > 0:
          try:
            stdout.writeLine("--", opt.name, trailing)
          except IOError:
            discard
        if argAbbr in filterKind and len(opt.abbr) > 0:
          try:
            stdout.writeLine('-', opt.abbr, trailing)
          except IOError:
            discard

    let completion = splitCompletionLine()
    # If we're not asked to complete a command line the result is an empty list
    if len(completion) != 0:
      var cmdStack = @[rootCmd]
      # Try to understand what the active chain of commands is without parsing the
      # whole command line
      for tok in completion[1..^1]:
        if not tok.startsWith('-'):
          let subCmd = findSubCmd(cmdStack[^1], tok)
          if subCmd != nil: cmdStack.add(subCmd)

      let cur_word = completion[^1]
      let prev_word = if len(completion) > 2: completion[^2] else: ""
      let prev_prev_word = if len(completion) > 3: completion[^3] else: ""

      if cur_word.startsWith('-'):
        # Show all the options matching the prefix input by the user
        let isFullName = cur_word.startsWith("--")
        var option_word = cur_word
        option_word.removePrefix('-')

        for i in countdown(cmdStack.len - 1, 0):
          let argFilter =
            if isFullName:
              {argName}
            elif len(cur_word) > 1:
              # If the user entered a single hypen then we show both long & short
              # variants
              {argAbbr}
            else:
              {argName, argAbbr}

          showMatchingOptions(cmdStack[i], option_word, argFilter)
      elif (prev_word.startsWith('-') or
          (prev_word == "=" and prev_prev_word.startsWith('-'))):
        # Handle cases where we want to complete a switch choice
        # -switch
        # -switch=
        var option_word = if len(prev_word) == 1: prev_prev_word else: prev_word
        option_word.removePrefix('-')

        let opt = findOpt(cmdStack, option_word)
        if opt != nil:
          for arg in getArgCompletions(opt, cur_word):
            try:
              stdout.writeLine(arg)
            except IOError:
              discard
      elif cmdStack[^1].hasSubCommands:
        # Show all the available subcommands
        for subCmd in subCmds(cmdStack[^1]):
          if startsWithIgnoreStyle(subCmd.name, cur_word):
            try:
              stdout.writeLine(subCmd.name)
            except IOError:
              discard
      else:
        # Full options listing
        for i in countdown(cmdStack.len - 1, 0):
          showMatchingOptions(cmdStack[i], "", {argName, argAbbr})

      stdout.flushFile()

      return

  proc lazyHelpAppInfo(flags: set[HelpFlag], defaultValueDescs: seq[string]): HelpAppInfo =
    HelpAppInfo(
      copyrightBanner: copyrightBanner,
      appInvocation: appInvocation(),
      terminalWidth: termWidth,
      hasVersion: version.len > 0,
      flags: flags,
      defaultValueDescs: defaultValueDescs
    )

  template getDefaultValueDescs(): seq[string] =
    var defaultValueDescs = newSeq[string](fieldSetters.len)
    for i in 0 ..< fieldSetters.len:
      defaultValueDescs[i] = fieldSetters[i][5]()
    defaultValueDescs

  template processHelpAndVersionOptions(optKey, optVal: string) =
    let key = optKey
    if cmpIgnoreStyle(key, "help") == 0:
      let defaultValueDescs = getDefaultValueDescs()
      help.showHelp(lazyHelpAppInfo(optVal.toHelpFlags, defaultValueDescs), activeCmds)
    elif version.len > 0 and cmpIgnoreStyle(key, "version") == 0:
      help.helpOutput version, "\p"
      flushOutputAndQuit QuitSuccess

  for kind, key, val in getopt(cmdLine):
    when key isnot string:
      let key = string(key)
    case kind
    of cmdLongOption, cmdShortOption:
      processHelpAndVersionOptions(key, val)

      var opt = findOpt(activeCmds, key)
      if opt == nil:
        # We didn't find the option.
        # Check if it's from the default command and activate it if necessary:
        let subCmdDiscriminator = lastCmd.getSubCmdDiscriminator
        if subCmdDiscriminator != nil:
          if subCmdDiscriminator.defaultSubCmd != -1:
            let defaultCmd = subCmdDiscriminator.subCmds[subCmdDiscriminator.defaultSubCmd]
            opt = findOpt(defaultCmd.opts, key)
            if opt != nil:
              result.activateCmd(subCmdDiscriminator, defaultCmd)
          else:
            discard

      if opt != nil:
        result.applySetter(opt.idx, val)
      elif not ignoreUnknown:
        fail "Unrecognized option '" & key & "'"

    of cmdArgument:
      if lastCmd.hasSubCommands:
        processHelpAndVersionOptions(key, val)

      block processArg:
        let subCmdDiscriminator = lastCmd.getSubCmdDiscriminator
        if subCmdDiscriminator != nil:
          let subCmd = findCmd(subCmdDiscriminator.subCmds, key)
          if subCmd != nil:
            result.activateCmd(subCmdDiscriminator, subCmd)
            break processArg

        if nextArgIdx == -1:
          fail lastCmd.noMoreArgsError

        result.applySetter(nextArgIdx, key)

        if not fieldSetters[nextArgIdx][4]:
          nextArgIdx = lastCmd.getNextArgIdx(nextArgIdx)

    else:
      discard

  let subCmdDiscriminator = lastCmd.getSubCmdDiscriminator
  if subCmdDiscriminator != nil and
     subCmdDiscriminator.defaultSubCmd != -1 and
     fieldCounters[subCmdDiscriminator.idx] == 0:
    let defaultCmd = subCmdDiscriminator.subCmds[subCmdDiscriminator.defaultSubCmd]
    result.activateCmd(subCmdDiscriminator, defaultCmd)

  if secondarySources != nil:
    try:
      secondarySources(result, secondarySourcesRef)
    except ConfigurationError as err:
      fail "Failed to load secondary sources: '" & err.msg & "'"

  proc processMissingOpts(
      conf: var Configuration, cmd: CmdInfo) {.raises: [ConfigurationError].} =
    for opt in cmd.opts:
      if fieldCounters[opt.idx] == 0:
        let envKey = constructEnvKey(envVarsPrefix, opt.name)

        try:
          if existsEnv(envKey):
            let envContent = getEnv(envKey)
            if opt.envVarValueSep.len == 0:
              conf.applySetter(opt.idx, envContent)
            else:
              for v in envContent.split(opt.envVarValueSep):
                conf.applySetter(opt.idx, v.strip(chars = {'\t', ' '}))
          elif secondarySourcesRef.setters[opt.idx](conf, secondarySourcesRef):
            # all work is done in the config file setter,
            # there is nothing left to do here.
            discard
          elif opt.hasDefault:
            fieldSetters[opt.idx][1](conf, Opt.none(string))
          elif opt.required:
            fail "The required option '" & opt.name & "' was not specified"
        except ValueError as err:
          fail "Option '" & opt.name & "' failed to parse: '" & err.msg & "'"

  for cmd in activeCmds:
    result.processMissingOpts(cmd)

  if not isNil(onLoaded):
    try:
      onLoaded(result)
    except ConfigurationError as err:
      fail "Failed to setup the logger: '" & err.msg & "'"

  for cmd in activeCmds:
    for opt in cmd.opts:
      if optObsolete in opt.flags and fieldCounters[opt.idx] != 0:
        obsoleteCmdOptAux(typeof(Configuration), opt.humaneName(), opt.obsoleteMsg)

template load*(
    Configuration: type,
    cmdLine = commandLineParams(),
    version = "",
    copyrightBanner = "",
    printUsage = true,
    quitOnFailure = true,
    ignoreUnknown = false,
    secondarySources: untyped = nil,
    envVarsPrefix = appInvocation(),
    termWidth = 0,
    onLoaded: untyped = nil
): untyped =
  ## Loads an annotated configuration object. For each option, the first
  ## available value wins: command line, environment, secondary sources, then
  ## the declared default. Sequences collect repeated command-line values
  ## without merging values from lower-priority sources.
  ##
  ## * `cmdLine` supplies arguments without the executable name; by default it
  ##   uses the current process arguments.
  ## * `version` enables `--version` when nonempty. `copyrightBanner` appears
  ##   above help. `termWidth` overrides help width; zero detects terminal width.
  ## * `envVarsPrefix` defaults to the executable or script name. Environment
  ##   keys are formed with `constructEnvKey`.
  ## * `secondarySources` is a callback receiving the command-line-populated
  ##   configuration and `sources: ref SecondarySources`. This generated type
  ##   is available inside the template; define the callback inline. Register
  ##   files or text with `addConfigFile` or `addConfigFileContent`.
  ## * `onLoaded` receives a mutable configuration after all values and defaults
  ##   have been applied. Use it for validation or derived values. Both callbacks
  ##   must be GC-safe and may raise `ConfigurationError`.
  ## * `ignoreUnknown` skips unknown named options, not extra positional arguments.
  ## * `quitOnFailure` prints an error and exits on invalid configuration when
  ##   true; false raises `ConfigurationError` instead. `printUsage` is currently
  ##   unused and does not change this behavior.
  ##
  ## `--help` and `--version` print and exit successfully regardless of
  ## `quitOnFailure`. Outside NimScript, a shell completion request prints
  ## suggestions and returns a default-initialized object without loading values
  ## or calling callbacks; it does not exit the application.
  block:
    let secondarySourcesRef = generateSecondarySources(Configuration)
    loadImpl(Configuration, cmdLine, version,
             copyrightBanner, printUsage, quitOnFailure, ignoreUnknown,
             secondarySourcesRef, secondarySources, envVarsPrefix, termWidth, onLoaded)

func defaults*(Configuration: type): Configuration =
  ## Loads without command-line arguments or secondary sources, raising
  ## `ConfigurationError` if required values are missing. Environment variables
  ## are still consulted, so the result is not necessarily just declared defaults.
  load(Configuration, cmdLine = @[], printUsage = false, quitOnFailure = false)

func dispatchImpl(cliProcSym, cliArgs, loadArgs: NimNode): NimNode =
  # Here, we'll create a configuration object with fields matching
  # the CLI proc params. We'll also generate a call to the designated proc
  let configType = genSym(nskType, "CliConfig")
  let configFields = newTree(nnkRecList)
  let configVar = genSym(nskLet, "config")
  var dispatchCall = newCall(cliProcSym)

  for param in cliArgs.routineParams:
    # Replace symbol with ident
    let paramName = ident param.name.identName
    var
      fieldName =
        if param.pragmas != nil:
          newTree(nnkPragmaExpr, paramName, copy param.pragmas)
        else:
          paramName
      fieldType = copy param.typ

    # If an argument doesn't specify a type, we infer it from the default value
    if fieldType.kind == nnkEmpty:
      if param.defaultValue.kind == nnkEmpty:
        error "Please provide either a default value or type of the parameter",
          param.name
      fieldType = newCall(bindSym"typeof", copy param.defaultValue)

    # Turn any default parameters into the confutils's `defaultValue` pragma
    if param.defaultValue.kind != nnkEmpty:
      if fieldName.kind != nnkPragmaExpr:
        fieldName = newTree(nnkPragmaExpr, fieldName, newTree(nnkPragma))
      fieldName[1].add newColonExpr(
        bindSym"defaultValue", copy param.defaultValue)

    configFields.add newIdentDefs(fieldName, fieldType)
    dispatchCall.add newTree(nnkDotExpr, configVar, paramName)

  let cliConfigType = nnkTypeSection.newTree(
    nnkTypeDef.newTree(
      configType,
      newEmptyNode(),
      nnkObjectTy.newTree(
        newEmptyNode(),
        newEmptyNode(),
        configFields)))

  var loadConfigCall = newCall(bindSym"load", configType)
  for p in loadArgs: loadConfigCall.add p

  result = quote do:
    `cliConfigType`
    let `configVar` = `loadConfigCall`
    `dispatchCall`

macro dispatch*(fn: typed, args: varargs[untyped]): untyped =
  ## Generates a configuration object from `fn`'s parameters, loads it, then
  ## calls `fn` with the resulting values. Parameter pragmas become field pragmas,
  ## and parameter defaults become `defaultValue` pragmas.
  ## Additional arguments are forwarded to `load`, for example
  ## `dispatch(greet, version = "1.0")`. Use explicit parameter types for
  ## predictable parsing, and guard dispatch with `when isMainModule` in modules
  ## that should also be importable.
  if fn.kind != nnkSym or
     fn.symKind notin {nskProc, nskFunc, nskMacro, nskTemplate}:
    error "The first argument to `confutils.dispatch` should be a callable symbol"

  let fnImpl = fn.getImpl
  result = dispatchImpl(fnImpl.name, fnImpl.params, args)
  debugMacroResult "Dispatch Code"

macro cli*(args: varargs[untyped]): untyped =
  ## Defines and dispatches an anonymous command-line procedure from the final
  ## `do` block. Its parameters accept configuration pragmas, as with `dispatch`.
  ## Arguments before the block are forwarded to `load`.
  if args.len == 0:
    error "The cli macro expects a do block", args

  let doBlock = args[^1]
  if doBlock.kind notin {nnkDo, nnkLambda}:
    error "The last argument to `confutils.cli` should be a do block", doBlock

  args.del(args.len - 1)

  # Create a new anonymous proc we'll dispatch to
  let cliProcName = genSym(nskProc, "cli")
  var cliProc = newTree(nnkProcDef, cliProcName)
  # Copy everything but the name from the do block:
  for i in 1 ..< doBlock.len: cliProc.add doBlock[i]

  # Generate the final code
  result = newStmtList(cliProc, dispatchImpl(cliProcName, cliProc.params, args))

  debugMacroResult "CLI Code"

func load*(f: TypedInputFile): f.ContentType =
  ## Reads and decodes a typed input file. Both `ContentType` and `Format` must
  ## be specified in the file type; omitting either is a compile-time error.
  ## For `Txt`, passes the entire file string to `ContentType.init`; other
  ## formats delegate to `loadFile(Format, path, ContentType)`.
  ## File and decoding errors follow the selected reader's behavior and are
  ## not wrapped in `ConfigurationError` by this overload.
  when f.Format is Unspecified or f.ContentType is Unspecified:
    {.fatal: "To use `InputFile.load`, please specify the Format and ContentType of the file".}

  when f.Format is Txt:
    # TODO: implement a proper Txt serialization format
    mixin init
    f.ContentType.init readFile(f.string).string
  else:
    mixin loadFile
    loadFile(f.Format, f.string, f.ContentType)

{.pop.}
