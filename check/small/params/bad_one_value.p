// Only one of the values has the bug: the others say so each.
// want: count___n_1: proven
// want: count___n_2: proven
// want: count___n_3: BUG assertion failed: 3 is too many
param n: int;
machine M { start state S { entry { assert n < 3, format("{0} is too many", n); } } }
test param (n in [1, 2, 3]) count [main=M]: { M };
