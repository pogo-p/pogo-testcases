// The keys of a map come in no order that a program can rest on.
machine M {
  start state S {
    entry {
      var m: map[int, int];
      var k: seq[int];
      m[2] = 5;
      m[1] = 5;
      k = keys(m);
      assert sizeof(k) == 2 && k[0] != k[1];
      assert k[0] < k[1]; // fails
    }
  }
}
Proof { prove default; }
