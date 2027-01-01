// Values are copied, a set has each value once, and what isn't there can be taken out of a set.
// want: one: proven
machine M { start state S { entry {
  var a: seq[int]; var b: seq[int]; var s: set[int]; var m: map[int, seq[int]];
  a += (0, 1); b = a; b += (1, 2); assert sizeof(a) == 1 && sizeof(b) == 2;
  s += (1); s += (1); assert sizeof(s) == 1; s -= (2); s -= (1); assert sizeof(s) == 0;
  m[1] = a; a[0] = 5; assert m[1][0] == 1; m[1] += (0, 9); assert m[1][0] == 9 && sizeof(m[1]) == 2;
  assert keys(m)[0] == 1 && sizeof(values(m)) == 1 && !(2 in m);
} } }
test one [main=M]: { M };
