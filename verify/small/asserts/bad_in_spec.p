// Both asserts are in a spec, which sees the message in the step that sends it.
event eNext: int;
spec Small observes eNext {
  start state S {
    on eNext do (got: int) {
      assert got > 0; // fails
      assert got > 5; // fails
    }
  }
}
machine M {
  var n: int;
  start state S {
    entry { send this, eNext, n; }
    ignore eNext;
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
