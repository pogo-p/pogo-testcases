// The null of a function without a result isn't something else.
machine M {
  start state S {
    entry {
      assert nothing() != null; // fails
    }
  }
  fun nothing() { }
}
Proof { prove default; }
