// The elements of a seq of events can be null.
event eA;
machine M {
  var all: seq[event];
  start state S {
    entry {
      if (sizeof(all) == 1) {
        assert all[0] != null; // fails
        assert all[0] != eA; // fails
      }
    }
    ignore eA;
  }
}
Proof { prove default; }
