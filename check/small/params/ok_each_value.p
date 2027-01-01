// A test with parameters is one test for each combination, named after the values.
// want: sum___a_1__b_true: proven
// want: sum___a_1__b_false: proven
// want: sum___a_2__b_true: proven
// want: sum___a_2__b_false: proven
param a: int; param b: bool;
machine M { start state S { entry { assert a == 1 || a == 2; assert b || !b; } } }
test param (a in [1, 2], b in [true, false]) sum [main=M]: { M };
