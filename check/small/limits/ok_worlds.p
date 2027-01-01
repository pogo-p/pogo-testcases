// Only some of the values of a pure function are tried, as check.worlds says: no proof.
// check: worlds=2
// want: one: tested
pure wants(m: machine): bool;
event eHello: bool;
machine Node { start state S { entry (c: machine) { send c, eHello, wants(this); } } }
machine M { start state S { entry { new Node(this); new Node(this); new Node(this); } on eHello do (b: bool) { } } }
test one [main=M]: { M, Node };
