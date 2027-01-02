// An exit breaks the rule, not the handler.
event eLeave;
machine M {
  var n: int;
  start state S {
    entry { send this, eLeave; }
    on eLeave goto T;
    exit { n = n + 1; }
  }
  state T { ignore eLeave; }
}
init-condition forall (m: M) :: m.n == 0;
invariant zero: forall (m: M) :: m.n == 0; // fails
Proof { prove zero; prove default; }
