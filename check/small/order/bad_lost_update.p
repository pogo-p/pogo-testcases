// Two clients read, then write: the classic. Each is in the trace.
// want: two: BUG assertion failed: an update is lost
// says: two: Client(3) sends eWrite 1
// says: two: Client(4) sends eWrite 1
event eRead: machine; event eValue: int; event eWrite: int;
machine Store { var v: int; var writes: int; start state S {
  on eRead do (who: machine) { send who, eValue, v; }
  on eWrite do (n: int) { v = n; writes = writes + 1; assert v == writes, "an update is lost"; } } }
machine Client { var store: Store; start state S { entry (s: Store) { store = s; send s, eRead, this; } on eValue do (v: int) { send store, eWrite, v + 1; } } }
machine M { start state S { entry { var s: Store; s = new Store(); new Client(s); new Client(s); } } }
test two [main=M]: { M, Store, Client };
