// A goto hands over a value; exit runs before entry; a goto to its own state runs both again.
// want: one: proven
machine M { var log: seq[string]; start state S { entry { goto T, 1; } exit { log += (sizeof(log), "exit S"); } }
  state T { entry (n: int) { log += (sizeof(log), "entry T"); if (n == 1) { goto T, 2; } assert sizeof(log) == 4 && log[0] == "exit S" && log[2] == "exit T"; } exit { log += (sizeof(log), "exit T"); } } }
test one [main=M]: { M };
