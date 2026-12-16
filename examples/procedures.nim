import confutils

proc greet(name {.desc: "Name to greet".}: string,
           count {.desc: "Number of greetings".}: int = 1) =
  for i in 0 ..< count:
    echo "Hello ", name

when isMainModule:
  dispatch(greet)
