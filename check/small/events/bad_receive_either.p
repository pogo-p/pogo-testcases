// A receive with two cases takes what comes first, and either can.
// want: one: BUG assertion failed: the timeout came first
event eAnswer; event eTimeout;
machine Sends { start state S { entry (m: machine) { if ($) { send m, eAnswer; send m, eTimeout; } else { send m, eTimeout; send m, eAnswer; } } } }
machine M { start state S { entry { new Sends(this); receive { case eAnswer: { } case eTimeout: { assert false, "the timeout came first"; } } } ignore eAnswer, eTimeout; } }
test one [main=M]: { M, Sends };
