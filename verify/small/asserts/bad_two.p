// Two asserts of one step: a run that fails the second has to pass the first.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      assert n > 5; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
