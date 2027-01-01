// A raised event is handled at once, before the queue.
// want: one: proven
event eQueued; event eRaised: int;
machine M { var raised: bool; start state S { entry { send this, eQueued; raise eRaised, 3; } on eRaised do (n: int) { raised = true; assert n == 3; } on eQueued do { assert raised; } } }
test one [main=M]: { M };
