import std/strutils
import confutils

type Copy = object
  destination {.argument, desc: "Destination directory".}: string
  sources {.argument, desc: "Files to copy".}: seq[string]
  verbose {.abbr: "v", desc: "Print each operation".}: bool

proc validate(conf: var Copy) {.raises: [ConfigurationError].} =
  if conf.sources.len == 0:
    raise newException(ConfigurationError, "provide at least one source file")

let conf = Copy.load(onLoaded = validate)
echo conf.sources.join(","), " -> ", conf.destination, " verbose=", conf.verbose
