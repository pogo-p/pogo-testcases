// One of two clients is never answered, and the other always is: the spec keeps each apart.
// want: two: BUG liveness: Each ended in hot state Some
// says: two: Each in Some
event eAsk: machine; event eAnswer: machine;
spec Each observes eAsk, eAnswer { var open: set[machine]; start cold state None { on eAsk goto Some with (m: machine) { open += (m); } }
  hot state Some { on eAsk do (m: machine) { open += (m); } on eAnswer do (m: machine) { open -= (m); if (sizeof(open) == 0) { goto None; } } } }
machine Server { var first: machine; start state S { on eAsk do (m: machine) { if (first == null || first == m) { first = m; send m, eAnswer, m; } } } }
machine Client { start state S { entry (s: Server) { send s, eAsk, this; } on eAnswer do (m: machine) { assert m == this; } } }
machine M { start state S { entry { var s: Server; s = new Server(); new Client(s); new Client(s); } } }
test two [main=M]: assert Each in { M, Server, Client };
