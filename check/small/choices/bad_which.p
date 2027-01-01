// The steps say what each choice gave.
// want: coin: BUG assertion failed: no
// says: coin: M(1) chooses false at bad_which.p:13
// want: number: BUG assertion failed: two
// says: number: N(1) chooses 2 at bad_which.p:14
// want: element: BUG assertion failed: b
// says: element: E(1) chooses "b" of ["a", "b"] at bad_which.p:15
// want: fair: BUG assertion failed: no
// says: fair: F(1) chooses false at bad_which.p:16
// want: call: BUG assertion failed: no
// says: call: C(1) chooses false at bad_which.p:17

machine M { start state S { entry { var b: bool; b = $; assert b, "no"; } } }
machine N { start state S { entry { assert choose(3) != 2, "two"; } } }
machine E { start state S { entry { var s: seq[string]; s += (0, "a"); s += (1, "b"); assert choose(s) != "b", "b"; } } }
machine F { start state S { entry { var b: bool; b = $$; assert b, "no"; } } }
machine C { start state S { entry { assert choose(), "no"; } } }
test coin [main=M]: { M };
test number [main=N]: { N };
test element [main=E]: { E };
test fair [main=F]: { F };
test call [main=C]: { C };
