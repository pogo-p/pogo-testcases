// An assert on another text than format gives.
machine M {
  start state S {
    entry {
      var s: string;
      s = format("{0}-{1}", 1, "a");
      assert s != "1-a"; // fails
    }
  }
}
Proof { prove default; }
