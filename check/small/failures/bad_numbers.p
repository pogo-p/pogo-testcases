// want: divide: BUG division by zero
// want: modulo: BUG division by zero
machine D { var n: int; start state S { entry { n = 1 / n; } } }
machine R { var n: int; start state S { entry { n = 1 % n; } } }
test divide [main=D]: { D };
test modulo [main=R]: { R };
