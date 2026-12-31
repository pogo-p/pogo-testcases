// Null is one value of the type: with a null, b still has all of them.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      if (a == null) {
        assert b == null; // fails
      }
      if (a != null) {
        assert b != null; // fails
      }
    }
  }
}
Proof { prove default; }
