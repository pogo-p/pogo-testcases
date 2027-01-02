// Choosing from a map gives one of its keys.
machine M {
  start state S {
    entry {
      var m: map[int, int];
      var k: int;
      m[5] = 1;
      m[7] = 2;
      k = choose(m);
      assert k in m;
      assert m[k] < 3;
    }
  }
}
Proof { prove default; }
