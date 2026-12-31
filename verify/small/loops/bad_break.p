// A loop that only a break ends.
machine M {
  var n: int;
  start state S {
    entry {
      while (true) {
        if (n > 5) { break; }
        n = n + 1;
      }
      assert n < 9; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
