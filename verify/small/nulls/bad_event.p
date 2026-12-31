// A variable of type event can be null, or an event.
machine M {
  var e: event;
  start state S {
    entry {
      assert e != null; // fails
      assert e == halt; // fails
    }
    ignore eA;
  }
}
init-condition forall (m: M) :: m.e == null || m.e == halt || m.e == eA;
event eA;
Proof { prove default; }
