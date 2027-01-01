// The spec fails in the step that sends, though the event is never taken.
// want: one: BUG assertion failed: sent
// says: one: M(1) sends eGo to M(1)
// says: one: Never in S
event eGo;
spec Never observes eGo { start state S { on eGo do { assert false, "sent"; } } }
machine M { start state S { entry { send this, eGo; } defer eGo; } }
test one [main=M]: assert Never in { M };
