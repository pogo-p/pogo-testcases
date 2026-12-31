// An event sent as a payload arrives as an event or null.
event eNext: event;
machine M {
  var e: event;
  start state S {
    entry {
      send this, eNext, e;
    }
    on eNext do (got: event) {
      assert got == eNext || got == halt || got == null;
    }
  }
}
Proof { prove default; }
