// want: one: BUG choose from 0 values
machine M { start state S { entry { var s: set[int]; var i: int; i = choose(s); } } }
test one [main=M]: { M };
