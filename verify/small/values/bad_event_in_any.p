// An event in an any can be any event.
event eA;
event eB: int;
machine M {
  var one: any;
  start state S {
    entry {
      var e: event;
      e = one as event;
      assert e == eA || e == halt || e == null; // fails
    }
    ignore eA, eB;
  }
}
Proof { prove default; }
