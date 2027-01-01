// refused: a test parameter value must be a bool or int literal
enum tKind { A, B }
param k: tKind;
machine M { start state S { entry { } } }
test param (k in [A, B]) one [main=M]: { M };
