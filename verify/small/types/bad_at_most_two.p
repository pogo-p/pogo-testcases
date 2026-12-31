// At most two values but null: two variables can differ, and three can't all.
type tId;
machine M {
  var a: tId;
  var b: tId;
  var c: tId;
  start state S {
    entry {
      if (a != null && b != null && c != null) {
        assert a == b || a == c || b == c; // unproved
        assert a == b; // fails
      }
    }
  }
}
init-condition forall (x: tId, y: tId, z: tId) :: x != null && y != null && z != null ==> x == y || y == z || x == z;
Proof { prove default; }
