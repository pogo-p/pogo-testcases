// The machine halts behind its send; the one it sent to goes on.
// verify: machines=2 depth=3
event eTold;
machine M {
  var other: M;
  start state S {
    entry {
      if (other != this) {
        send other, eTold;
        raise halt;
      }
    }
    on eTold do { assert false; } // fails
  }
}
init-condition forall (m: M) :: m.other != default(M);
invariant known: forall (m: M) :: m.other != default(M);
Proof { prove known; prove default using known; }
