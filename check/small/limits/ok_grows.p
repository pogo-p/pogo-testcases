// What grows for ever can't be searched to its end.
// check: max-steps=50
// want: one: tested
// says: one: cut
event eTick: int;
machine M { start state S { entry { send this, eTick, 0; } on eTick do (n: int) { send this, eTick, n + 1; } } }
test one [main=M]: { M };
