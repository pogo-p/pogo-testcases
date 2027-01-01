// Specs and functions read parameters too.
// want: limit___most_1: BUG assertion failed: more than 1
// want: limit___most_2: proven
param most: int;
event eGo;
spec AtMost observes eGo { var n: int; start state S { on eGo do { n = n + 1; assert n <= limit(), format("more than {0}", most); } } }
fun limit(): int { return most; }
machine M { start state S { entry { announce eGo; announce eGo; } } }
test param (most in [1, 2]) limit [main=M]: assert AtMost in { M };
