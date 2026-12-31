// A message carries a value of an abstract type, and a spec keeps the ones it saw.
type tId;
event eId: tId;
spec Once observes eId {
  var seen: set[tId];
  start state S {
    on eId do (id: tId) {
      assert !(id in seen); // fails
      seen += (id);
    }
  }
}
machine M {
  var a: tId;
  var b: tId;
  start state S {
    entry { send this, eId, a; send this, eId, b; }
    on eId do (id: tId) {
      assert id == a || id == b; // unproved
      assert id != null; // fails
    }
  }
}
init-condition Once.seen == default(set[tId]);
Proof { prove default; }
