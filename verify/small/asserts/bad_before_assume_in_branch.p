// The same in one branch; the other goes on.
machine M {
  var n: int;
  start state S {
    entry {
      if (n > 5) {
        assert n != 7; // fails
        assume false;
      }
      assert n > 0; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
