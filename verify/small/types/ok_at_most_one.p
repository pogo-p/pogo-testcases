// At most one value but null, as an init condition, which a proof of a step doesn't assume.
type tId;
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry {
      if (a != null && b != null) {
        assert a == b; // unproved
      }
    }
  }
}
init-condition forall (x: tId, y: tId) :: x != null && y != null ==> x == y;
Proof { prove default; }
