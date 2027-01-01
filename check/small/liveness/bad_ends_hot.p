// The server may lose the question: then nothing moves any more, and the spec is still hot.
// want: one: BUG liveness: Answered ended in hot state Waits
// says: one: chooses false at bad_ends_hot.p:8
// says: one: Answered in Waits
// says: one: M(1) in S
event eAsk: machine; event eAnswer;
spec Answered observes eAsk, eAnswer { start cold state Idle { on eAsk goto Waits; ignore eAnswer; } hot state Waits { on eAnswer goto Idle; } }
machine Server { start state S { on eAsk do (who: machine) { if ($) { send who, eAnswer; } } } }
machine M { start state S { entry { send new Server(), eAsk, this; } on eAnswer do { } } }
test one [main=M]: assert Answered in { M, Server };
