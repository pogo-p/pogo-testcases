// refused: to is a P keyword
event eGo;
machine M { var to: machine; start state S { entry { send to, eGo; } } }
test one [main=M]: { M };
