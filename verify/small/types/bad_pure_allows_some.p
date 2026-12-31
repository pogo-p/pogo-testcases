// That some value is allowed leaves the variable free.
type tId;
pure allowed(id: tId): bool;
machine M {
  var a: tId;
  start state S {
    entry {
      assert a == null; // fails
      assert allowed(a); // fails
    }
  }
}
init-condition exists (x: tId) :: x != null && allowed(x);
Proof { prove default; }
