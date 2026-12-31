// The step breaks the invariant too, in the runs that pass its assert.
machine M {
  var n: int;
  var done: bool;
  start state S {
    entry {
      assert n > 0; // fails
      done = true;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10 && !m.done;
invariant waits: forall (m: M) :: !m.done; // fails
Proof { prove waits; prove default; }
