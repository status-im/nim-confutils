# confutils
# Copyright (c) 2018-2026 Status Research & Development GmbH
# Licensed under either of
#  * Apache License, version 2.0, ([LICENSE-APACHE](LICENSE-APACHE))
#  * MIT license ([LICENSE-MIT](LICENSE-MIT))
# at your option.
# This file may not be copied, modified, or distributed except according to
# those terms.

import unittest2, ../confutils

type
  Cmd = enum
    cmd1
    cmd2

  InnerCmd = enum
    inner1
    inner2

  # Options declared after the `case` section that holds the sub-commands.
  TestConf = object
    case cmd {.command.}: Cmd
    of Cmd.cmd1:
      opt1 {.
        defaultValue: "opt1 default"
        desc: "opt1 desc"
        name: "opt1" }: string
    of Cmd.cmd2:
      discard

    verbose {.
      defaultValue: false
      desc: "verbose desc"
      name: "verbose" }: bool
    level {.
      defaultValue: 1
      desc: "level desc"
      name: "level" }: int

  TestDefaultConf = object
    case cmd {.
      command
      defaultValue: Cmd.cmd1 }: Cmd
    of Cmd.cmd1:
      opt1 {.
        defaultValue: "opt1 default"
        desc: "opt1 desc"
        name: "opt1" }: string
    of Cmd.cmd2:
      discard

    verbose {.
      defaultValue: false
      desc: "verbose desc"
      name: "verbose" }: bool

  TestNestedConf = object
    case cmd {.command.}: Cmd
    of Cmd.cmd1:
      case innerCmd {.command.}: InnerCmd
      of InnerCmd.inner1:
        innerOpt1 {.
          defaultValue: "innerOpt1 default"
          desc: "innerOpt1 desc"
          name: "inner-opt1" }: string
      of InnerCmd.inner2:
        discard

      cmd1Opt {.
        defaultValue: "cmd1Opt default"
        desc: "cmd1Opt desc"
        name: "cmd1-opt" }: string
    of Cmd.cmd2:
      discard

    verbose {.
      defaultValue: false
      desc: "verbose desc"
      name: "verbose" }: bool

suite "test options declared after the sub-command case":
  test "sub-command is found, option keeps its default":
    let conf = TestConf.load(cmdLine = @["cmd1"])
    check:
      conf.cmd == Cmd.cmd1
      conf.opt1 == "opt1 default"
      conf.verbose == false
      conf.level == 1

  test "option set before the sub-command":
    let conf = TestConf.load(cmdLine = @["--verbose", "--level=3", "cmd2"])
    check:
      conf.cmd == Cmd.cmd2
      conf.verbose == true
      conf.level == 3

  test "option set after the sub-command":
    let conf = TestConf.load(cmdLine = @["cmd2", "--verbose", "--level=3"])
    check:
      conf.cmd == Cmd.cmd2
      conf.verbose == true
      conf.level == 3

  test "option set after the sub-command next to a sub-command option":
    let conf = TestConf.load(cmdLine = @[
      "cmd1", "--opt1=foobar", "--verbose=true", "--level=2"
    ])
    check:
      conf.cmd == Cmd.cmd1
      conf.opt1 == "foobar"
      conf.verbose == true
      conf.level == 2

suite "test options declared after the default sub-command case":
  test "default sub-command with only a top-level option":
    let conf = TestDefaultConf.load(cmdLine = @["--verbose"])
    check:
      conf.cmd == Cmd.cmd1
      conf.opt1 == "opt1 default"
      conf.verbose == true

  test "default sub-command with a sub-command option":
    let conf = TestDefaultConf.load(cmdLine = @["--opt1=foobar", "--verbose"])
    check:
      conf.cmd == Cmd.cmd1
      conf.opt1 == "foobar"
      conf.verbose == true

  test "explicit sub-command":
    let conf = TestDefaultConf.load(cmdLine = @["cmd2", "--verbose"])
    check:
      conf.cmd == Cmd.cmd2
      conf.verbose == true

suite "test options declared after a nested sub-command case":
  test "nested sub-command is found":
    let conf = TestNestedConf.load(cmdLine = @["cmd1", "inner1"])
    check:
      conf.cmd == Cmd.cmd1
      conf.innerCmd == InnerCmd.inner1
      conf.innerOpt1 == "innerOpt1 default"
      conf.cmd1Opt == "cmd1Opt default"
      conf.verbose == false

  test "options of every level around the nested sub-command":
    let conf = TestNestedConf.load(cmdLine = @[
      "--verbose", "cmd1", "--cmd1-opt=foo", "inner1", "--inner-opt1=bar"
    ])
    check:
      conf.cmd == Cmd.cmd1
      conf.innerCmd == InnerCmd.inner1
      conf.innerOpt1 == "bar"
      conf.cmd1Opt == "foo"
      conf.verbose == true

  test "options set after the nested sub-command":
    let conf = TestNestedConf.load(cmdLine = @[
      "cmd1", "inner2", "--cmd1-opt=foo", "--verbose"
    ])
    check:
      conf.cmd == Cmd.cmd1
      conf.innerCmd == InnerCmd.inner2
      conf.cmd1Opt == "foo"
      conf.verbose == true
