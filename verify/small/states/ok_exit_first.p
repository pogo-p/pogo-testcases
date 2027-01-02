// The state's exit runs before the next one's entry, and after what led to it.
machine M {
  var n: int;
  start state S {
    entry {
      n = 1;
      goto T;
    }
    exit {
      assert n == 1;
      n = 2;
    }
  }
  state T {
    entry {
      assert n == 2; // unproved
    }
  }
}
init-condition forall (m: M) :: m.n == 0;
Proof { prove default; }
