// want: one: proven
pure twice(n: int): int = n * 2;
pure less(a: int, b: int): bool = a < b;
machine M { start state S { entry { assert twice(4) == 8 && less(1, twice(1)); } } }
test one [main=M]: { M };
