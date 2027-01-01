// refused: check can't run foreign functions, give them a body in P: now
fun now(): int;
machine M { start state S { entry { assert now() > 0; } } }
test one [main=M]: { M };
