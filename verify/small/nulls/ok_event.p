// Null of type event is no event, and the default.
event eA;
event eB: int;
machine M {
  var e: event;
  start state S {
    entry {
      e = null;
      assert e == null;
      assert e == default(event);
      assert e != eA; // unproved
      assert e != eB; // unproved
      e = eB;
      assert e == eB;
      assert e != eA;
      assert e != null; // unproved
    }
    ignore eA, eB;
  }
}
Proof { prove default; }
