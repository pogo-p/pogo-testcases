// The init condition allows only one leader.
// want: one: proven
pure leads(m: machine): bool;
init-condition forall (a: Node, b: Node) :: leads(a) && leads(b) ==> a == b;
event eHello: (who: machine, leads: bool);
machine Node { start state S { entry (c: machine) { send c, eHello, (who = this, leads = leads(this)); } } }
machine M { var n: int; start state S { entry { new Node(this); new Node(this); } on eHello do (h: (who: machine, leads: bool)) { if (h.leads) { n = n + 1; } assert n < 2, "two leaders"; } } }
test one [main=M]: { M, Node };
