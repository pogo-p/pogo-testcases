// At most one value but null, as an init condition: a variable has that one or null.
type tId;
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry {
      assert a == b; // fails
      assert a != null; // fails
    }
  }
}
init-condition forall (x: tId, y: tId) :: x != null && y != null ==> x == y;
Proof { prove default; }
