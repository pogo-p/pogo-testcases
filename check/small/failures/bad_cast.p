// want: kind: BUG 3 is not a value of the cast
// want: number: BUG "x" is not a value of the cast
machine Other { start state S { } }
machine C { start state S { entry { var a: any; var o: Other; a = 3; o = a as Other; } } }
machine N { start state S { entry { var a: any; var n: int; a = "x"; n = a as int; } } }
test kind [main=C]: { C, Other };
test number [main=N]: { N };
