// A type with one value but null: the variable has that one or null.
type tId;
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry {
      if (a != null && b != null) {
        assert a == b;
        assert a != b; // fails
      }
    }
  }
}
axiom forall (x: tId, y: tId) :: x != null && y != null ==> x == y;
Proof { prove default; }
