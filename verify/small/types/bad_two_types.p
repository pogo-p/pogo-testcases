// Null of one type says nothing of the other type.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      if (a == null) {
        assert k == null; // fails
      }
    }
  }
}
Proof { prove default; }
