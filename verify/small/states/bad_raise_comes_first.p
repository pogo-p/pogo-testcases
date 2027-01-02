// A raised event is taken before one that was sent earlier.
event eSent;
event eRaised;
machine M {
  var raised: bool;
  start state S {
    entry {
      send this, eSent;
      raise eRaised;
    }
    on eRaised do { raised = true; }
    on eSent do {
      assert !raised; // fails
    }
  }
}
init-condition forall (m: M) :: !m.raised;
Proof { prove default; }
