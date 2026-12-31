// A value of an abstract type can be null.
type tId;
type tKey;
machine M {
  var a: tId;
  var b: tId;
  var k: tKey;
  start state S {
    entry {
      assert a != null; // fails
    }
  }
}
Proof { prove default; }
