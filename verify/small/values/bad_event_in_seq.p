// An event in a seq can be any event.
event eA;
event eB: int;
machine M {
  var all: seq[event];
  start state S {
    entry {
      if (sizeof(all) == 1) {
        assert all[0] == eA || all[0] == halt || all[0] == null; // fails
      }
    }
    ignore eA, eB;
  }
}
Proof { prove default; }
