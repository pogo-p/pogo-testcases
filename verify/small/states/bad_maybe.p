// The function leaves the state in one of two runs.
machine M {
  start state S {
    entry {
      leaves(choose(2));
      assert false; // fails
    }
  }
  state T { }
  fun leaves(n: int) {
    if (n == 1) { goto T; }
  }
}
Proof { prove default; }
