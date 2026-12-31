// Both asserts are in the second step, on a message from the first.
event eNext: int;
machine M {
  var n: int;
  start state S {
    entry { send this, eNext, n; }
    on eNext do (got: int) {
      assert got > 0; // fails
      assert got > 5; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
