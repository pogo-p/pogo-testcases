// verify: machines=2
// A machine that another makes after a loop fails in a later step. That nobody sends eGo to Main takes an invariant.
event eGo;
machine Main {
  start state S { // unproved
    entry {
      var i: int;
      while (i < 2) { i = i + 1; }
      send new Child(5), eGo;
    }
  }
}
machine Child {
  var n: int;
  start state S {
    entry (k: int) { n = k; }
    on eGo do {
      assert n < 5; // fails
    }
  }
}
Proof { prove default; }
