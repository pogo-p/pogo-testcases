// A machine that halted takes nothing, not even what it sent itself before.
// verify: depth=3
event eGo;
machine M {
  start state S {
    entry {
      send this, eGo;
      raise halt;
    }
    on eGo do { assert false; } // unproved
  }
  fun ends() { raise halt; }
}
Proof { prove default; }
