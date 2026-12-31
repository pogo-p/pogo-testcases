// The same call: n has grown by one too when it is back.
event eGo;
machine M {
  var n: int;
  var k: int;
  start state S {
    entry {
      var before: int;
      before = n;
      send this, eGo;
      k = asks(n);
      assert k == n; // unproved
      assert k == before; // fails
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
