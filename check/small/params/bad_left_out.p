// A parameter that the test doesn't name is 0 or false.
// want: some___a_1: BUG assertion failed: b is 0
param a: int; param b: int; param c: bool;
machine M { start state S { entry { assert !c; assert b != 0, "b is 0"; } } }
test param (a in [1]) some [main=M]: { M };
