// What a pure function says of each value leaves the variable free.
type tId;
pure allowed(id: tId): bool;
machine M {
  var a: tId;
  start state S {
    entry {
      assert a == null; // fails
    }
  }
}
init-condition forall (x: tId) :: x == null || allowed(x);
Proof { prove default; }
