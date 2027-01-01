// A deferred event waits for a state that takes it, and comes before those sent later.
// want: one: proven
event eFirst; event eNext; event eSecond;
machine M { var n: int; start state S { entry { send this, eFirst; send this, eNext; send this, eSecond; } defer eFirst, eSecond; on eNext goto T; }
  state T { on eFirst do { assert n == 0; n = 1; } on eSecond do { assert n == 1; n = 2; } } }
test one [main=M]: { M };
