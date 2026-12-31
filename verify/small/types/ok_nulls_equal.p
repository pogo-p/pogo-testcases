// There is one null for each type.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      if (a == null && b == null) {
        assert a == b;
      }
      if (a == null && b != null) {
        assert a != b;
      }
      assert default(tId) == null;
    }
  }
}
Proof { prove default; }
