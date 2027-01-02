// What is left of a division below 0 isn't above 0.
machine M {
  start state S {
    entry {
      var n: int;
      n = 5 - choose(10);
      assert (n / 3) * 3 + n % 3 == n;
      assert n % 3 > -3 && n % 3 < 3;
      assert n % 3 >= 0; // fails
    }
  }
}
Proof { prove default; }
