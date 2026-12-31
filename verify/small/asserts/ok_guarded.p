// Asserts that the branch around them makes true.
machine M {
  var n: int;
  start state S {
    entry {
      if (n > 5) {
        assert n > 0;
        assert n > 5;
      }
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
