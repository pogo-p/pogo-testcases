// A spec's start entry fails before a loop that never ends.
event eAny;
spec Watch observes eAny {
  start state S {
    entry {
      var n: int;
      assert false; // fails
      while (true) { n = n + 1; }
    }
    ignore eAny;
  }
}
machine M {
  start state S {
    entry { send this, eAny; }
    ignore eAny;
  }
}
Proof { prove default; }
