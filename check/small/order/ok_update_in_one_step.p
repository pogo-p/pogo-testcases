// The same in one step.
// want: two: proven
event eAdd: int;
machine Store { var v: int; var adds: int; start state S { on eAdd do (n: int) { v = v + n; adds = adds + 1; assert v == adds; } } }
machine Client { start state S { entry (s: Store) { send s, eAdd, 1; } } }
machine M { start state S { entry { var s: Store; s = new Store(); new Client(s); new Client(s); } } }
test two [main=M]: { M, Store, Client };
