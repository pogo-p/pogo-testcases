// A schedule may be longer than check.max-steps while it still finds new states.
// check: max-steps=50
// want: one: proven
event eTick: int;
machine M { start state S { entry { send this, eTick, 300; } on eTick do (n: int) { if (n > 0) { send this, eTick, n - 1; } } } }
test one [main=M]: { M };
