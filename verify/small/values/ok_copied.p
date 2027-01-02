// A seq is copied as it is assigned or passed.
machine M {
  var s: seq[int];
  start state S {
    entry {
      var t: seq[int];
      s = default(seq[int]);
      s += (0, 1);
      t = s;
      grows(t);
      assert sizeof(t) == 1 && t[0] == 1;
      assert sizeof(s) == 2 && s[0] == 3;
    }
  }
  fun grows(x: seq[int]) {
    x += (0, 7);
    x += (0, 8);
    s += (0, sizeof(x));
  }
}
Proof { prove default; }
