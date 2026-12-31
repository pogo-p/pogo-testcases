// An event in an any, or in a seq of any, is an event or null, not a message.
event eA;
machine M {
  var one: any;
  var all: seq[any];
  start state S {
    entry {
      var e: event;
      e = one as event;
      assert e == eA || e == halt || e == null;
      if (sizeof(all) > 0) {
        e = all[0] as event;
        assert e == eA || e == halt || e == null;
      }
    }
    ignore eA;
  }
}
Proof { prove default; }
