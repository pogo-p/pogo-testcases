// The same with the halt in a function.
// verify: depth=3
event eGo;
machine M {
  start state S {
    entry {
      send this, eGo;
      ends();
    }
    on eGo do { assert false; } // unproved
  }
  fun ends() { raise halt; }
}
Proof { prove default; }
