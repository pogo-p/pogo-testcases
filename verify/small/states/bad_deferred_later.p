// What a state defers, the next one takes.
event eWork;
event eBegin;
machine M {
  start state Waits {
    entry {
      send this, eWork;
      send this, eBegin;
    }
    defer eWork;
    on eBegin goto Works;
  }
  state Works {
    on eWork do {
      assert false; // fails
    }
    ignore eBegin;
  }
}
Proof { prove default; }
