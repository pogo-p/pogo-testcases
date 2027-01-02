// There is nothing to choose in an empty seq.
machine M {
  start state S {
    entry {
      var s: seq[int];
      var i: int;
      i = choose(s); // fails
    }
  }
}
Proof { prove default; }
