// A seq of an abstract type: its elements can be any, the same and null too.
type tId;
machine M {
  var all: seq[tId];
  start state S {
    entry {
      if (sizeof(all) == 2) {
        assert all[0] == all[1]; // fails
        assert all[0] != null; // fails
      }
    }
  }
}
Proof { prove default; }
