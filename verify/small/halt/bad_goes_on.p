// The machine takes its own message.
// verify: depth=3
event eGo;
machine M {
  start state S {
    entry {
      send this, eGo;
      print "on";
    }
    on eGo do { assert false; } // fails
  }
  fun ends() { raise halt; }
}
Proof { prove default; }
