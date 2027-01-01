// refused: a spec can't send
event eGo;
spec Sends observes eGo { start state S { on eGo do { send null as machine, eGo; } } }
machine M { start state S { entry { announce eGo; } } }
test one [main=M]: assert Sends in { M };
