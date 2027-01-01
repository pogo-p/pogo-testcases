// Every value is tried: a scenario for each is satisfied by some schedule.
// want: one: proven
// says: one: scenario Zero: satisfied in
// says: one: scenario Two: satisfied in
event eN: int;
scenario Zero observes eN { start hot state S { on eN do (n: int) { if (n == 0) { goto T; } } } cold state T { ignore eN; } }
scenario Two observes eN { start hot state S { on eN do (n: int) { if (n == 2) { goto T; } } } cold state T { ignore eN; } }
machine M { start state S { entry { announce eN, choose(3); } } }
test one [main=M]: { M };
