// The init condition keeps the ids apart, and the step breaks that.
// verify: machines=2 depth=3
type tId;
machine M {
  var id: tId;
  start state S { entry { id = null; } }
}
init-condition forall (m: M, n: M) :: m.id == n.id ==> m == n;
invariant apart: forall (m: M, n: M) :: m.id == n.id ==> m == n; // fails
Proof { prove apart; prove default; }
