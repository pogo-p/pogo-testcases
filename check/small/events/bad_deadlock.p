// A receive for an event that nobody sends.
// want: one: BUG deadlock: M(1) is blocked in receive
// says: one: M(1) waits to receive
// says: one: M(1) in S, waiting
event eAnswer;
machine M { start state S { entry { receive { case eAnswer: { } } } } }
test one [main=M]: { M };
