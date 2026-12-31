// The events in a seq, a set, a map and a tuple are events or null, not messages.
event eA;
machine M {
  var all: seq[event];
  var some: set[event];
  var by: map[int, event];
  var of: map[event, int];
  var both: (e: event, n: int);
  start state S {
    entry {
      var e: event;
      if (sizeof(all) > 0) {
        assert all[0] == eA || all[0] == halt || all[0] == null;
      }
      foreach (e in some) {
        assert e == eA || e == halt || e == null;
      }
      if (3 in by) {
        assert by[3] == eA || by[3] == halt || by[3] == null;
      }
      foreach (e in keys(of)) {
        assert e == eA || e == halt || e == null;
      }
      assert both.e == eA || both.e == halt || both.e == null;
    }
    ignore eA;
  }
}
Proof { prove default; }
