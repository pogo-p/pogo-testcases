// Only null is left as the variable's value.
type tId;
machine M {
  var a: tId;
  var seen: set[int];
  start state S {
    entry {
      assert a == null;
      assert sizeof(seen) == 0;
    }
  }
}
init-condition forall (m: M, x: tId) :: m.a == x ==> x == null;
init-condition forall (m: M) :: sizeof(m.seen) == 0;
invariant null_only: forall (m: M) :: m.a == null;
invariant empty: forall (m: M) :: sizeof(m.seen) == 0;
Proof { prove null_only, empty; prove default using null_only, empty; }
