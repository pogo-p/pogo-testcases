// The failure is the third time round: the steps show each, and the state has the values that it failed with.
// want: one: BUG assertion failed: 3 rounds
// says: one: M(1) sends eTick 2 to M(1) at bad_later_step.p:6
// says: one: M(1) in S, rounds = 3
event eTick: int;
machine M { var rounds: int; start state S { entry { send this, eTick, 1; } on eTick do (n: int) { rounds = n; assert n < 3, "3 rounds"; send this, eTick, n + 1; } } }
test one [main=M]: { M };
