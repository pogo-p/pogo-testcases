// A client that asks again for ever, as the server never has to answer: $ may always say no.
// want: one: BUG liveness: Answered
// says: one: loop
event eAsk: machine; event eAnswer; event eBusy;
spec Answered observes eAsk, eAnswer { start cold state Idle { on eAsk goto Waits; ignore eAnswer; } hot state Waits { on eAnswer goto Idle; ignore eAsk; } }
machine Server { start state S { on eAsk do (who: machine) { if ($) { send who, eAnswer; } else { send who, eBusy; } } } }
machine M { var s: Server; start state S { entry { s = new Server(); send s, eAsk, this; } on eBusy do { send s, eAsk, this; } on eAnswer do { } } }
test one [main=M]: assert Answered in { M, Server };
