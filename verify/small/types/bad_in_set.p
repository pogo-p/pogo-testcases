// A set of an abstract type: an init condition says what it holds.
type tId;
machine M {
  var a: tId;
  var b: tId;
  var ids: set[tId];
  start state S {
    entry {
      assert b in ids; // fails
      assert a == b; // unproved
      assert !(null in ids); // fails
    }
  }
}
init-condition forall (m: M, x: tId) :: x in m.ids ==> x == m.a;
Proof { prove default; }
