// A seq in an any has a length that is not negative, and events that are no messages.
event eA;
machine M {
  var one: any;
  start state S {
    entry {
      var all: seq[event];
      if (one != null) {
        all = one as seq[event];
        assert sizeof(all) >= 0;
        if (sizeof(all) > 0) {
          assert all[0] == eA || all[0] == halt || all[0] == null;
        }
      }
    }
    ignore eA;
  }
}
Proof { prove default; }
