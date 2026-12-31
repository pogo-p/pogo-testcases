// The second assert holds wherever the first did not fail.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 5; // fails
      assert n > 0;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
