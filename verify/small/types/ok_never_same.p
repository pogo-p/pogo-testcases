// The init condition keeps the ids apart, and no step changes one.
// verify: machines=2 depth=3
type tId;
machine M {
  var id: tId;
  var n: int;
  start state S { entry { n = 1; } }
}
init-condition forall (m: M, n: M) :: m.id == n.id ==> m == n;
init-condition forall (m: M) :: m.n == 0;
invariant apart: forall (m: M, n: M) :: m.id == n.id ==> m == n;
Proof { prove apart; prove default; }
