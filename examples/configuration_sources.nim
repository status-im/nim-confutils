import std/[os, strutils]
import confutils

type Config = object
  logLevel {.name: "log-level", desc: "Logging level", defaultValue: "info".}: string
  peer {.desc: "Peer address", envVarValueSep: ",".}: seq[string]

# Pass cmdLine explicitly when embedding a CLI or testing it.
let conf = Config.load(cmdLine = commandLineParams(), envVarsPrefix = "BOOK")
echo conf.logLevel, " peers=", conf.peer.join(",")
