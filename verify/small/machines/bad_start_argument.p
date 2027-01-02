// A machine starts with what the one that makes it says, which isn't always above 0.
machine Main {
  start state S {
    entry {
      new Child(1);
      new Child(0);
    }
  }
}
machine Child {
  start state S {
    entry (k: int) {
      assert k > 0; // fails
    }
  }
}
Proof { prove default; }
