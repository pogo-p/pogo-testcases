// want: index: BUG index 3 out of range (size 1)
// want: key: BUG map has no key "b"
// want: insert: BUG seq insert needs
// want: remove: BUG index 1 out of range (size 1)
// want: twice: BUG map already has key 1
machine I { var s: seq[int]; var n: int; start state S { entry { s += (0, 1); n = s[3]; } } }
machine K { var m: map[string, int]; var n: int; start state S { entry { m["a"] = 1; n = m["b"]; } } }
machine N { var s: seq[int]; start state S { entry { s += (2, 1); } } }
machine R { var s: seq[int]; start state S { entry { s += (0, 1); s -= (1); } } }
machine T { var m: map[int, int]; start state S { entry { m += (1, 1); m += (1, 2); } } }
test index [main=I]: { I };
test key [main=K]: { K };
test insert [main=N]: { N };
test remove [main=R]: { R };
test twice [main=T]: { T };
