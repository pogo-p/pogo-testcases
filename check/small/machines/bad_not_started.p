// The bug comes before the other machine has run at all.
// want: one: BUG assertion failed: early
// says: one: Other(2) hasn't started
machine Other { start state S { entry { } } }
machine M { start state S { entry { new Other(); assert false, "early"; } } }
test one [main=M]: { M, Other };
