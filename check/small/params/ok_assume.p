// assume leaves out combinations.
// want: pairs___a_1__b_2: proven
// want: pairs___a_1__b_3: proven
// want: pairs___a_2__b_3: proven
param a: int; param b: int;
machine M { start state S { entry { assert a < b; } } }
test param (a in [1, 2, 3], b in [1, 2, 3]) assume (a < b) pairs [main=M]: { M };
