// Only one branch never ends.
machine M {
  var n: int;
  start state S {
    entry {
      if (n > 3) {
        assert n > 5; // fails
        while (true) { } // endless
      }
      assert n > 0; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
