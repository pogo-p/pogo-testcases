// Two asserts behind a receive: each needs its own trace.
event eGo: int;
machine M {
  var n: int;
  start state S {
    entry {
      send this, eGo, n;
      receive {
        case eGo: (got: int) {
          assert got > 0; // fails
          assert got > 5; // fails
        }
      }
      assert n != 8; // fails
    }
    ignore eGo;
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
