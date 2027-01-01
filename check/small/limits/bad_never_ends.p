// With fail-on-maxsteps, a schedule that goes on is a bug.
// check: max-steps=50 fail-on-maxsteps=true
// want: one: BUG the schedule may never end
event eTick;
machine M { start state S { entry { send this, eTick; } on eTick do { send this, eTick; } } }
test one [main=M]: { M };
