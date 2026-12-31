// Equality of an abstract type is an equality.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      if (a == b) {
        assert b == a;
        assert (a == null) == (b == null);
      }
    }
  }
}
Proof { prove default; }
