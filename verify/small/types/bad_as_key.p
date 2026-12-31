// An abstract type as the key of a map.
type tId;
machine M {
  var a: tId;
  var seen: map[tId, bool];
  start state S {
    entry {
      assert a in seen; // fails
      assert seen[a]; // fails
    }
  }
}
init-condition forall (m: M, x: tId) :: x in m.seen ==> x == m.a;
Proof { prove default; }
