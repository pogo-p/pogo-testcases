// A pure function without a body may be anything that the init conditions allow: each is tried.
// want: one: BUG assertion failed: two leaders
// says: one: pure functions without a body take table
pure leads(m: machine): bool;
event eHello: (who: machine, leads: bool);
machine Node { start state S { entry (c: machine) { send c, eHello, (who = this, leads = leads(this)); } } }
machine M { var n: int; start state S { entry { new Node(this); new Node(this); } on eHello do (h: (who: machine, leads: bool)) { if (h.leads) { n = n + 1; } assert n < 2, "two leaders"; } } }
test one [main=M]: { M, Node };
