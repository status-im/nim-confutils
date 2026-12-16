import confutils

type Hello = object
  name {.desc: "Name to greet", defaultValue: "World".}: string
  count {.desc: "Number of greetings", defaultValue: 1.}: int

let conf = Hello.load()
for i in 0 ..< conf.count:
  echo "Hello ", conf.name
