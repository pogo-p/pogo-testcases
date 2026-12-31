// A variable of type event can hold any event, or null.
event eA;
event eB: int;
machine M {
  var e: event;
  start state S {
    entry {
      assert e == eA || e == eB || e == halt; // fails
      assert e == eA || e == halt || e == null; // fails
    }
    ignore eA, eB;
  }
}
Proof { prove default; }
