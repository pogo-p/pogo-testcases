// One assert in a branch, and two behind it.
machine M {
  var n: int;
  start state S {
    entry {
      if (n > 3) {
        assert n > 5; // fails
      }
      assert n > 0; // fails
      assert n != 7; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
