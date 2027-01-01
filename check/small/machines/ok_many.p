// Five of a kind that nothing tells apart are searched once, not in each of their 120 orders, and the count is still right.
// want: five: proven
// want: three: proven
param n: int;
event eUp: machine;
machine Counter { var up: set[machine]; start state S { entry { } on eUp do (m: machine) { assert !(m in up); up += (m); assert sizeof(up) <= 5; } } }
machine User { start state S { entry (c: Counter) { send c, eUp, this; } } }
machine Five { start state S { entry { var c: Counter; var i: int; c = new Counter(); while (i < 5) { new User(c); i = i + 1; } } } }
machine Three { start state S { entry { var c: Counter; var i: int; c = new Counter(); while (i < 3) { new User(c); i = i + 1; } } } }
test five [main=Five]: { Five, Counter, User };
test three [main=Three]: { Three, Counter, User };
