// An event sent as a payload can be the event that carries it.
event eNext: event;
machine M {
  var e: event;
  start state S {
    entry {
      send this, eNext, e;
    }
    on eNext do (got: event) {
      assert got != eNext; // fails
    }
  }
}
Proof { prove default; }
