// A pure function without a body may tell two values apart.
type tId;
pure allowed(id: tId): bool;
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry {
      if (a != null && b != null && a != b) {
        assert allowed(a) == allowed(b); // fails
      }
    }
  }
}
Proof { prove default; }
