// The divisor can be 0.
machine M {
  start state S {
    entry {
      var n: int;
      n = 4 / choose(2); // fails
    }
  }
}
Proof { prove default; }
