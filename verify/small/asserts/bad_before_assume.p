// An assert before an assume that never holds: the step does not end, but the assert fails.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      assume false;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
