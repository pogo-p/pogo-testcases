// The state is entered with what the goto says.
machine M {
  start state S {
    entry { goto T, choose(3); }
  }
  state T {
    entry (k: int) {
      assert k < 2; // fails
    }
  }
}
Proof { prove default; }
