// By way of a third machine, a later message can come first.
// want: one: BUG assertion failed: the later one came first
event eN: int; event ePass: (who: machine, n: int);
machine Relay { start state S { on ePass do (p: (who: machine, n: int)) { send p.who, eN, p.n; } } }
machine Gets { var last: int; start state S { on eN do (n: int) { assert n > last, "the later one came first"; last = n; } } }
machine M { start state S { entry { var g: Gets; g = new Gets(); send new Relay(), ePass, (who = g, n = 1); send g, eN, 2; } } }
test one [main=M]: { M, Relay, Gets };
