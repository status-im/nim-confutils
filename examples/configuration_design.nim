import confutils

type
  Logging = object
    logLevel {.name: "log-level", desc: "Logging level", defaultValue: "info".}: string
  Config = object
    logging {.flatten: (logLevel: "warn").}: Logging
    summary {.ignore.}: string
    workers {.desc: "Worker count", defaultValue: 2.}: int

proc prepare(conf: var Config) {.raises: [ConfigurationError].} =
  if conf.workers < 1:
    raise newException(ConfigurationError, "--workers must be positive")
  conf.summary = conf.logging.logLevel & " workers=" & $conf.workers

let conf = Config.load(onLoaded = prepare)
echo conf.summary
