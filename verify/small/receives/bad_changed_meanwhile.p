// The function waits in a receive, whose handler changes the variable.
// verify: depth=4
event eGo;
machine M {
  var n: int;
  start state S {
    entry {
      var before: int;
      before = n;
      send this, eGo;
      waits();
      assert n == before + 1; // unproved
      assert n == before; // fails
    }
    ignore eGo;
  }
  fun waits() {
    receive { case eGo: { n = n + 1; } }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
