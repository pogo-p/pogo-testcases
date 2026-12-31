// The same without the asserts that can fail.
type tId;
machine M {
  var a: tId;
  var b: tId;
  var ids: set[tId];
  start state S {
    entry {
      if (b in ids) {
        assert a == b;
      }
      if (null in ids) {
        assert a == null;
      }
    }
  }
}
init-condition forall (m: M, x: tId) :: x in m.ids ==> x == m.a;
invariant only: forall (m: M, x: tId) :: x in m.ids ==> x == m.a;
Proof { prove only; prove default using only; }
