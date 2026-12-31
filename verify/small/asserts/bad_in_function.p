// The second assert is in a function that the step calls.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      low();
    }
  }
  fun low() {
    assert n > 5; // fails
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
