// An assert before a loop that never ends.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      while (true) { } // endless
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
