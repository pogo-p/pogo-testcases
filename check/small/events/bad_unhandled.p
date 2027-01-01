// An event in a state that doesn't mention it.
// want: one: BUG can't handle event eGo in state S
// says: one: M(1) in S
event eGo;
machine M { start state S { entry { send this, eGo; } } }
test one [main=M]: { M };
