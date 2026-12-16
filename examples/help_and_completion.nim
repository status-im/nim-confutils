import std/os
import confutils

type Config = object
  output {.desc: "Output file", defaultValue: "report.txt",
           defaultValueDesc: "report.txt in the current directory",
           longDesc: "The report is written after all inputs have been processed.",
           separator: "Output options:".}: OutFile
  trace {.debug, desc: "Print diagnostic events".}: bool
  internal {.hidden, desc: "Internal switch".}: bool
  oldOutput {.name: "old-output", obsolete: "Use --output instead",
              desc: "Legacy output path".}: Option[OutFile]

let conf = Config.load(version = "1.0.0", copyrightBanner = "Report generator")
if not existsEnv("COMP_LINE"):
  echo conf.output
