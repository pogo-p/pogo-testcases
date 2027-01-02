// choose(3) gives 0, 1 or 2.
machine M {
  start state S {
    entry {
      var i: int;
      i = choose(3);
      assert i >= 0 && i < 3;
      assert i < 2; // fails
    }
  }
}
Proof { prove default; }
