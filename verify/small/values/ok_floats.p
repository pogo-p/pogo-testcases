// Division and casts round toward 0.
machine M {
  start state S {
    entry {
      var f: float;
      f = 7 to float;
      f = f / 2.0;
      assert f == 3.5;
      assert f to int == 3;
      assert (0.0 - f) to int == -3;
      assert -7 / 2 == -3;
    }
  }
}
Proof { prove default; }
