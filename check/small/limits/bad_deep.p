// The bug is 200 steps deep.
// want: one: BUG assertion failed: at last
// says: one: steps before, see the trace
// says: one: M(1) dequeues eTick 200 in S
event eTick: int;
machine M { start state S { entry { send this, eTick, 1; } on eTick do (n: int) { assert n < 200, "at last"; send this, eTick, n + 1; } } }
test one [main=M]: { M };
