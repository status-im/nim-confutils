import std/strutils
import confutils

type Options = object
  user {.desc: "Account name", abbr: "u".}: string
  dryRun {.name: "dry-run", desc: "Show changes without applying them".}: bool
  tag {.desc: "Tag to attach; may be repeated".}: seq[string]
  retries {.desc: "Retry limit", defaultValue: 3.}: int
  label {.desc: "Optional display label".}: Option[string]

let conf = Options.load()
echo conf.user, " retries=", conf.retries, " dry-run=", conf.dryRun
echo "tags=", conf.tag.join(","), " label=", conf.label.get("(none)")
