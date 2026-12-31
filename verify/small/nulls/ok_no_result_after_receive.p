// A function without a result that waits in a receive gives null once it goes on.
event eGo;
machine M {
  var n: int;
  start state S { // unproved
    entry {
      send this, eGo;
      n = 1;
      if (waits() == null) { n = 2; }
      assert n == 2;
    }
  }
  fun waits() { receive { case eGo: { } } }
}
init-condition forall (m: M) :: m.n == 0;
Proof { prove default; }
