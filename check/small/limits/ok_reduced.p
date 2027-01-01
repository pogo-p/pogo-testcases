// A model that leaves out steps that only its own specs are known not to need: here the spec is the file's own.
// want: one: proven
//pogo:reduced
event eGo;
spec Sees observes eGo { start state S { on eGo do { } } }
machine M { start state S { entry { announce eGo; } } }
test one [main=M]: assert Sees in { M };
