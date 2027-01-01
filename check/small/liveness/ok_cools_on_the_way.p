// A spec that passes through a cold state has cooled, though it is hot again at the end of each step.
// want: one: proven
event eTick;
spec Ticks observes eTick { start hot state Owes { on eTick goto Paid; } cold state Paid { entry { goto Owes; } } }
machine M { start state S { entry { send this, eTick; } on eTick do { send this, eTick; } } }
test one [main=M]: assert Ticks in { M };
