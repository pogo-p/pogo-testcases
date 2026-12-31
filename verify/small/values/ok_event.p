// A variable of type event holds an event or null, not a message.
event eA;
event eB: int;
machine M {
  var e: event;
  start state S {
    entry {
      assert e == eA || e == eB || e == halt || e == null;
      if (e != null && e != halt && e != eA) {
        assert e == eB;
      }
    }
    ignore eA, eB;
  }
}
Proof { prove default; }
