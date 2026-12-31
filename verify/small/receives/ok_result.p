// A call that waits in a receive two functions down, and what it returns.
event eGo;
machine M {
  var n: int;
  var k: int;
  start state S {
    entry {
      var before: int;
      before = n;
      send this, eGo;
      k = asks(1);
      assert k == 2; // unproved
      assert n == before + 1; // unproved
    }
    ignore eGo;
  }
  fun asks(d: int): int { return waits(d) + 1; }
  fun waits(d: int): int {
    receive { case eGo: { n = n + 1; } }
    return d;
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
