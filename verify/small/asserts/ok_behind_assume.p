// Asserts that an assume makes true, and one that nothing reaches.
machine M {
  var n: int;
  start state S {
    entry {
      assume n > 5;
      assert n > 3;
      assume false;
      assert false;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
