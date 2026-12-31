// Asserts that fail in some round of a loop.
machine M {
  var n: int;
  start state S {
    entry {
      var i: int;
      while (i < 3) {
        assert n > i; // fails
        assert n != 7; // fails
        i = i + 1;
      }
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
