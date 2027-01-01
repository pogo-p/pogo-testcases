// A model that says itself that it follows a loop for a few rounds only.
// want: one: within limits
event eRounds;
scenario SomeRounds observes eRounds { start hot state S { on eRounds goto T; } cold state T { ignore eRounds; } }
machine M { start state S { entry { var i: int; while (i < 3) { i = i + 1; } announce eRounds; } } }
test one [main=M]: { M };
