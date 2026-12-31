// A function without a result gives null, wherever that is used.
machine M {
  var n: int;
  start state S {
    entry {
      var x: any;
      var all: seq[any];
      assert nothing() == null;
      assert nothing() == nothing();
      assert (nothing(), 1) == (null, 1);
      x = nothing();
      assert x == null;
      all += (0, nothing());
      assert all[0] == null;
      assert two() == null;
      assert n == 2;
    }
  }
  fun nothing() { }
  fun two() { n = 2; }
}
Proof { prove default; }
