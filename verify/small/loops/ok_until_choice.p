// A loop that only $ ends: endlessly many runs of one step, and nothing in it to fail.
machine M {
  var n: int;
  start state S {
    entry {
      var i: int;
      while ($) { }
      assert i == 0;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
