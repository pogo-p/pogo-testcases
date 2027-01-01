// A number without a value is each of check.pure-ints.
// check: pure-ints=0..3
// want: one: BUG assertion failed: 3 is too many
pure most(): int;
machine M { start state S { entry { send this, eGo; } on eGo do { assert most() < 3, format("{0} is too many", most()); } } }
event eGo;
test one [main=M]: { M };
