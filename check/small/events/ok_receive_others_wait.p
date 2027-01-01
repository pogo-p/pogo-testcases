// In a receive, other events wait in the queue, and come after it in order.
// want: one: proven
event eA; event eB; event eAnswer;
machine M { var n: int; start state S { entry { send this, eA; send this, eB; send this, eAnswer; receive { case eAnswer: { n = 1; } } assert n == 1; }
  on eA do { assert n == 1; n = 2; } on eB do { assert n == 2; } } }
test one [main=M]: { M };
