// The step that sends never ends, so no other step runs.
event eNext;
machine M {
  var n: int;
  start state S {
    entry {
      send this, eNext;
      while (true) { } // endless
    }
    on eNext do { assert false; } // unproved
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
