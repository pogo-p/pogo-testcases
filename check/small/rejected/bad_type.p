// refused: bad_type.p:2:53: type mismatch: got string, want int
machine M { var n: int; start state S { entry { n = "one"; } } }
test one [main=M]: { M };
