// want: one: proven
event eGo;
machine M { start state S { entry { send this, eGo; } ignore eGo; } }
test one [main=M]: { M };
