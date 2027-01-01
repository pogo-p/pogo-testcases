// The spec is hot until the answer comes, and it always does.
// want: one: proven
event eAsk: machine; event eAnswer;
spec Answered observes eAsk, eAnswer { start cold state Idle { on eAsk goto Waits; ignore eAnswer; } hot state Waits { on eAnswer goto Idle; } }
machine Server { start state S { on eAsk do (who: machine) { send who, eAnswer; } } }
machine M { start state S { entry { send new Server(), eAsk, this; } on eAnswer do { } } }
test one [main=M]: assert Answered in { M, Server };
