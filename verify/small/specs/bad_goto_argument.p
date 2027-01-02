// The spec enters its state with what the event carries.
event eA: int;
spec Sees observes eA {
  start state S {
    on eA goto T;
  }
  state T {
    entry (k: int) {
      assert k == 1; // fails
    }
    ignore eA;
  }
}
machine M {
  start state S {
    entry { announce eA, 2; }
  }
}
Proof { prove default; }
