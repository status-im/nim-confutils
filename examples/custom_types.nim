import std/[os, strutils]
import confutils
import confutils/std/net

type LogLevel = distinct string

proc parseCmdArg(T: type LogLevel, value: string): T =
  if value notin ["info", "debug", "warn"]:
    raise newException(ValueError, "expected info, debug, or warn")
  LogLevel(value)

proc completeCmdArg(T: type LogLevel, value: string): seq[string] =
  for level in ["info", "debug", "warn"]:
    if level.startsWith(value):
      result.add level

const loopback = parseIpAddress("127.0.0.1")

type Config = object
  level {.desc: "Logging level", defaultValue: LogLevel("info").}: LogLevel
  address {.desc: "Listening IP address", defaultValue: loopback.}: IpAddress
  port {.desc: "Listening port", defaultValue: 8080.}: Port

let conf = Config.load()
if not existsEnv("COMP_LINE"):
  echo string(conf.level), " ", conf.address, ":", uint16(conf.port)
