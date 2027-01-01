// choose(n) is 0 to n-1, choose(c) an element of a seq, a set or a map's keys.
// want: one: proven
machine M { start state S { entry { var n: int; var q: seq[int]; var s: set[int]; var m: map[int, bool]; var i: int;
  n = choose(4); assert n >= 0 && n < 4;
  q += (0, 5); q += (1, 7); i = choose(q); assert i in q;
  s += (5); s += (7); i = choose(s); assert i in s;
  m[5] = true; m[7] = false; i = choose(m); assert i in m;
} } }
test one [main=M]: { M };
