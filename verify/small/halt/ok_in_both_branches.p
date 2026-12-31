// The machine halts in either branch.
// verify: depth=3
event eGo;
machine M {
  start state S {
    entry {
      send this, eGo;
      if ($) { raise halt; } else { ends(); }
    }
    on eGo do { assert false; } // unproved
  }
  fun ends() { raise halt; }
}
Proof { prove default; }
