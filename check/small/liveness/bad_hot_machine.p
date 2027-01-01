// Also where the last message is lost by halting: the worker stops with the work in its queue.
// want: one: BUG liveness: Worked ended in hot state Owes
// says: one: halts
event eStop; event eWork; event eDone;
spec Worked observes eDone { start hot state Owes { on eDone goto Paid; } cold state Paid { } }
machine Worker { start state S { on eWork do { announce eDone; } on eStop do { raise halt; } } }
machine Stops { start state S { entry (w: machine) { send w, eStop; } } }
machine M { start state S { entry { var w: Worker; w = new Worker(); new Stops(w); send w, eWork; } } }
test one [main=M]: assert Worked in { M, Stops, Worker };
