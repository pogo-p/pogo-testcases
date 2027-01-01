// From two senders, either order.
// want: two: BUG assertion failed: 2 before 1
// says: two: dequeues eN 2
event eN: int;
machine Gets { var last: int; start state S { on eN do (n: int) { assert n == last + 1, format("{0} before {1}", n, last + 1); last = n; } } }
machine Sends { start state S { entry (c: (g: Gets, n: int)) { send c.g, eN, c.n; } } }
machine M { start state S { entry { var g: Gets; g = new Gets(); new Sends((g = g, n = 1)); new Sends((g = g, n = 2)); } } }
test two [main=M]: { M, Gets, Sends };
