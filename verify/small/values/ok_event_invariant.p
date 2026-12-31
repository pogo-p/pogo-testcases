// An invariant lists what every machine's variable can hold.
event eA;
event eB: int;
machine M {
  var e: event;
  start state S {
    entry {
      e = eB;
      send this, eA;
    }
    on eA do {
      e = eA;
    }
    ignore eB;
  }
}
invariant known: forall (m: M) :: m.e == eA || m.e == eB || m.e == halt || m.e == null;
Proof { prove known; prove default; }
