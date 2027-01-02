// A spec counts what is sent, before anybody takes it.
event eA: int;
spec Counts observes eA {
  var n: int;
  start state S {
    on eA do (k: int) {
      n = n + k;
      assert n < 3; // fails
    }
  }
}
machine M {
  start state S {
    entry {
      send this, eA, 1;
      send this, eA, 2;
    }
    ignore eA;
  }
}
init-condition Counts.n == 0;
Proof { prove default; }
