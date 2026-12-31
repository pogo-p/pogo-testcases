// An assert behind a loop with a round for each value below n.
machine M {
  var n: int;
  start state S {
    entry {
      var i: int;
      while (i < n) { i = i + 1; }
      assert i < 3; // fails
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
