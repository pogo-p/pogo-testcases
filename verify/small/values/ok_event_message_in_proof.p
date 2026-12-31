// An event that a proof speaks of can be a message, unlike one that a machine holds.
event eA: (n: int);
machine M {
  start state S {
    entry {
      send this, eA, (n = 1,);
    }
    on eA do (got: (n: int)) {
      assert got.n == 1;
    }
  }
}
invariant ones: forall (e: eA) :: sent e ==> e.n == 1;
Proof { prove ones; prove default using ones; }
