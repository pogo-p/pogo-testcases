// A machine that halts while another waits for its answer.
// want: one: BUG deadlock: M(1) is blocked in receive
// says: one: Server(2) halts
event eAsk: machine; event eAnswer;
machine Server { start state S { on eAsk do (m: machine) { if ($) { raise halt; } send m, eAnswer; } } }
machine M { start state S { entry { send new Server(), eAsk, this; receive { case eAnswer: { } } } } }
test one [main=M]: { M, Server };
