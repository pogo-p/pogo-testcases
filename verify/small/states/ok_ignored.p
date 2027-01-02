// What a state ignores is gone in the next one.
event eWork;
event eBegin;
machine M {
  start state Waits {
    entry {
      send this, eWork;
      send this, eBegin;
    }
    ignore eWork;
    on eBegin goto Works;
  }
  state Works {
    on eWork do {
      assert false; // unproved
    }
    ignore eBegin;
  }
}
Proof { prove default; }
