// A pure function gives the same for the same value.
type tId;
pure allowed(id: tId): bool;
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry {
      if (a == b) {
        assert allowed(a) == allowed(b);
      }
    }
  }
}
Proof { prove default; }
