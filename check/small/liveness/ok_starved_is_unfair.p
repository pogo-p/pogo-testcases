// The worker's event waits while the other machine goes round for ever. A fair scheduler lets the worker move, so this is no bug.
// want: one: proven
event eTick; event eWork; event eDone;
spec Worked observes eDone { start hot state Owes { on eDone goto Paid; } cold state Paid { } }
machine Clock { start state S { entry { send this, eTick; } on eTick do { send this, eTick; } } }
machine Worker { start state S { on eWork do { announce eDone; } } }
machine M { start state S { entry { new Clock(); send new Worker(), eWork; } } }
test one [main=M]: assert Worked in { M, Clock, Worker };
