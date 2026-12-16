import std/strutils
import confutils
import toml_serialization, toml_serialization/pkg/results
import json_serialization, json_serialization/pkg/results

type
  Command = enum
    serve, check
  Config = object
    configFile {.name: "config-file", desc: "TOML or JSON configuration file".}: Option[string]
    logLevel {.name: "log-level", desc: "Logging level", defaultValue: "info".}: string
    label {.desc: "Optional service label".}: Opt[string]
    case cmd {.command, defaultValue: Command.check.}: Command
    of Command.serve:
      port {.desc: "Listening port", defaultValue: 8080.}: uint16
    of Command.check:
      discard

let conf = Config.load(
  envVarsPrefix = "BOOK",
  secondarySources = proc(conf: Config, sources: ref SecondarySources) {.raises: [ConfigurationError].} =
    if conf.configFile.isSome:
      let path = InputFile(conf.configFile.get())
      if string(path).endsWith(".json"):
        sources.addConfigFile(Json, path)
      else:
        sources.addConfigFile(Toml, path)
)
case conf.cmd
of Command.serve:
  echo conf.logLevel, " port=", conf.port, " label=", conf.label.get("(none)")
of Command.check:
  echo "check ", conf.logLevel
