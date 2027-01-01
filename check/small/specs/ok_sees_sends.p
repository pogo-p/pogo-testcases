// A spec sees what is sent, when it is sent, and what is announced.
// want: one: proven
event eGo: int;
spec Counts observes eGo { var n: int; start state S { on eGo do (k: int) { n = n + 1; assert k == n; } } }
machine M { start state S { entry { send this, eGo, 1; announce eGo, 2; send this, eGo, 3; } ignore eGo; } }
test one [main=M]: assert Counts in { M };
