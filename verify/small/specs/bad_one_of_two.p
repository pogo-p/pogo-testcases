// Both specs see the event, and one of them fails.
event eA: int;
spec Two observes eA {
  start state S {
    on eA do (k: int) { assert k == 2; }
  }
}
spec One observes eA {
  start state S {
    on eA do (k: int) {
      assert k == 1; // fails
    }
  }
}
machine M {
  start state S {
    entry { announce eA, 2; }
  }
}
Proof { prove default; }
