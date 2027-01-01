// want: one: BUG send to a null machine
event eGo;
machine M { var who: machine; start state S { entry { send who, eGo; } } }
test one [main=M]: { M };
