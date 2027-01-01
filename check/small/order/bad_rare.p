// One order in thousands: random schedules mostly miss it, and every order doesn't.
// rare
// want: one: BUG assertion failed: all five said no
machine M { start state S { entry { var i: int; var no: int; while (i < 5) { if (choose(12) == 7) { no = no + 1; } i = i + 1; } assert no < 5, "all five said no"; } } }
test one [main=M]: { M };
