// A seq in an any can be empty.
event eA;
machine M {
  var one: any;
  start state S {
    entry {
      assert one == null || sizeof(one as seq[event]) > 0; // fails
    }
    ignore eA;
  }
}
Proof { prove default; }
