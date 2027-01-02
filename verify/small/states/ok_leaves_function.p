// Nothing runs after a goto, in the function or in what called it.
machine M {
  start state S {
    entry {
      leaves(1);
      assert false;
    }
  }
  state T { }
  fun leaves(n: int) {
    if (n == 1) { goto T; }
    assert n != 1;
  }
}
Proof { prove default; }
