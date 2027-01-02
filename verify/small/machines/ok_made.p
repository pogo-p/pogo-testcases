// A machine that is made is a machine, and of its kind.
machine Main {
  start state S {
    entry {
      var c: Child;
      c = new Child();
      assert c != default(Child);
      assert c is Child;
    }
  }
}
machine Child {
  start state S { }
}
Proof { prove default; }
