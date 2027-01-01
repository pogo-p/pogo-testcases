// Two tests with other specs: only the one that asserts the rule fails.
// want: rule: BUG assertion failed: two
// want: none: proven
event eGo;
spec Once observes eGo { var n: int; start state S { on eGo do { n = n + 1; assert n < 2, "two"; } } }
spec Any observes eGo { start state S { on eGo do { } } }
machine M { start state S { entry { announce eGo; announce eGo; } } }
test rule [main=M]: assert Once, Any in { M };
test none [main=M]: assert Any in { M };
