// The assume leaves some values for the assert behind it, and all for the one before.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      assume n > 3;
      assert n > 1;
      assert n > 5; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
