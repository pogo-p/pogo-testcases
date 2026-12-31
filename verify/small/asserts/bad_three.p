// Three asserts of one step, each stricter than the one before.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      assert n > 4; // fails
      assert n > 7; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
