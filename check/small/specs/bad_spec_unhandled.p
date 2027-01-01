// A spec has to handle what it observes in each of its states.
// want: one: BUG can't handle event eGo in state T
event eGo;
spec Goes observes eGo { start state S { on eGo goto T; } state T { } }
machine M { start state S { entry { announce eGo; announce eGo; } } }
test one [main=M]: assert Goes in { M };
