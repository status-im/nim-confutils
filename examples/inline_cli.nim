import confutils

cli do(name {.desc: "Name to greet", defaultValue: "World".}: string):
  echo "Hello ", name
