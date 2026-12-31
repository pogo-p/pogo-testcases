// The machine halts in one branch only.
// verify: depth=3
event eGo;
machine M {
  start state S {
    entry {
      send this, eGo;
      if ($) { raise halt; }
    }
    on eGo do { assert false; } // fails
  }
  fun ends() { raise halt; }
}
Proof { prove default; }
