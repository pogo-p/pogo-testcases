// The bug needs all four to have come, in any order.
// want: four: BUG assertion failed: all four
// says: four: eUp User(3)
// says: four: eUp User(6)
event eUp: machine;
machine Counter { var up: set[machine]; start state S { on eUp do (m: machine) { up += (m); assert sizeof(up) < 4, "all four"; } } }
machine User { start state S { entry (c: Counter) { send c, eUp, this; } } }
machine Four { start state S { entry { var c: Counter; var i: int; c = new Counter(); while (i < 4) { new User(c); i = i + 1; } } } }
test four [main=Four]: { Four, Counter, User };
