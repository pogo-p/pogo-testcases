// Nobody ever takes the deferred event, and the spec waits for what it would do.
// want: one: BUG liveness: Done ended in hot state Owes
// says: one: not taken yet: eWork
event eWork; event eDone;
spec Done observes eDone { start hot state Owes { on eDone goto Paid; } cold state Paid { } }
machine M { start state S { entry { send this, eWork; } defer eWork; } state T { on eWork do { announce eDone; } } }
test one [main=M]: assert Done in { M };
