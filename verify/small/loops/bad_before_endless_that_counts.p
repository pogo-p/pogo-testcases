// The same with a loop that has another state each round.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      while (true) { n = n + 1; } // endless
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
