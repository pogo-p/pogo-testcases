// verify: machines=2
// Each of two machines has its own value, and a pure function without a body tells them apart.
type tId;
pure allowed(id: tId): bool;
pure others(m: machine): set[machine];
event eId: tId;
machine M {
  var a: tId;
  start state S {
    entry {
      var o: machine;
      if (a != null && allowed(a)) {
        foreach (o in others(this)) { send o, eId, a; }
      }
    }
    on eId do (id: tId) {
      if (a != null && id != a) {
        assert allowed(a); // fails
      }
    }
  }
}
axiom forall (m: machine, o: machine) :: o in others(m) ==> o is M && o != m;
Proof { prove default; }
