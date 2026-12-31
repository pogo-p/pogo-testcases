// A null event is still null in a later step.
event eNext;
machine M {
  var e: event;
  start state S {
    entry {
      e = null;
      send this, eNext;
    }
    on eNext do {
      assert e != null; // fails
    }
  }
}
Proof { prove default; }
