// A halt that no state handles stops the machine, which breaks a rule about its state.
event eGo;
machine M {
  var told: bool;
  start state S {
    entry { told = true; send this, halt; }
    ignore eGo;
  }
}
spec Told observes halt { start state S { on halt do { assert false; } } } // fails
Proof { prove default; }
