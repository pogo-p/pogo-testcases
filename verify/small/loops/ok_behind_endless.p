// Nothing behind an endless loop runs.
machine M {
  var n: int;
  start state S {
    entry {
      while (true) { } // endless
      assert false;
    }
  }
}
init-condition forall (m: M) :: m.n >= 0 && m.n < 10;
Proof { prove default; }
