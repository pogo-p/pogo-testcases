// An abstract type inside of tuples.
type tId;
machine M {
  var at: (id: tId, next: (id: tId, same: bool));
  start state S {
    entry {
      if (at.id == null) {
        assert at.next.id == null; // fails
      }
      if (at.next.same) {
        assert at.id == at.next.id; // fails
      }
    }
  }
}
Proof { prove default; }
