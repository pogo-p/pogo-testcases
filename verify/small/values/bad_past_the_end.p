// A seq of two has nothing at 2.
machine M {
  start state S {
    entry {
      var s: seq[int];
      var x: int;
      s += (0, 1);
      s += (1, 1);
      x = s[choose(3)]; // fails
    }
  }
}
Proof { prove default; }
