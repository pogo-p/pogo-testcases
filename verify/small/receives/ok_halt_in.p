// A machine that waits in a receive takes a halt too, and then runs nothing more.
event eGo;
machine M {
  start state S {
    entry {
      send this, halt;
      receive { case eGo: { } }
      assert false; // unproved
    }
    ignore eGo;
  }
}
Proof { prove default; }
