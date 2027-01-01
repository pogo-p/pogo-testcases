// What one machine sends another arrives in the order it was sent.
// want: one: proven
event eN: int;
machine Gets { var last: int; start state S { on eN do (n: int) { assert n == last + 1; last = n; } } }
machine M { start state S { entry { var g: Gets; var i: int; g = new Gets(); while (i < 5) { i = i + 1; send g, eN, i; } } } }
test one [main=M]: { M, Gets };
