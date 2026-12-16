import confutils

type
  Command = enum
    status, remote
  RemoteCommand = enum
    list, add
  Config = object
    verbose {.abbr: "v", desc: "Print extra information".}: bool
    case cmd {.command, defaultValue: Command.status.}: Command
    of Command.status:
      short {.desc: "Use short output".}: bool
    of Command.remote:
      case remoteCmd {.command, defaultValue: RemoteCommand.list.}: RemoteCommand
      of RemoteCommand.list:
        discard
      of RemoteCommand.add:
        url {.argument, desc: "Remote URL".}: string

let conf = Config.load()
case conf.cmd
of Command.status:
  echo "status short=", conf.short, " verbose=", conf.verbose
of Command.remote:
  case conf.remoteCmd
  of RemoteCommand.list:
    echo "remote list"
  of RemoteCommand.add:
    echo "remote add ", conf.url
