// A foreach goes through all of the seq.
machine M {
  start state S {
    entry {
      var s: seq[int];
      var x: int;
      var n: int;
      s += (0, 1);
      s += (1, 2);
      s += (2, 4);
      foreach (x in s) { n = n + x; }
      assert n == 7;
      assert n == 3; // fails
    }
  }
}
Proof { prove default; }
