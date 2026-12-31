// Two machines with a value each: they can have the same one, null among them.
// verify: machines=2 depth=3
type tId;
event eId: tId;
machine M {
  var id: tId;
  var other: M;
  start state S {
    entry { send other, eId, id; }
    on eId do (got: tId) {
      assert got == id; // fails
      assert got != null; // fails
    }
  }
}
init-condition forall (m: M) :: m.other != default(M);
invariant known: forall (m: M) :: m.other != default(M);
Proof { prove known; prove default using known; }
