// The endless loop is in a function that the step calls behind the assert.
machine M {
  var n: int;
  start state S {
    entry {
      assert n > 0; // fails
      spin();
    }
  }
  fun spin() {
    while (true) { } // endless
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
