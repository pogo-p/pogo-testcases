// check: pure-ints=0..2
// want: one: proven
pure most(): int;
machine M { start state S { entry { send this, eGo; } on eGo do { assert most() < 3; } } }
event eGo;
test one [main=M]: { M };
