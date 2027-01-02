// Two choices of the same may differ.
machine M {
  start state S {
    entry {
      var a: int;
      var b: int;
      a = choose(2);
      b = choose(2);
      assert a == b; // fails
    }
  }
}
Proof { prove default; }
