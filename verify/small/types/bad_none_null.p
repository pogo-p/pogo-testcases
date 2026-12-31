// Two values that are not null can still differ.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      if (a != null && b != null) {
        assert a == b; // fails
      }
    }
  }
}
Proof { prove default; }
