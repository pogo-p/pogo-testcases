// A scenario that no schedule satisfies is no bug, and pogo says so.
// want: one: proven
// says: one: scenario Both: satisfied in 0 of
event eA; event eB;
scenario Both observes eA, eB { start hot state S { on eA goto T; ignore eB; } hot state T { on eB goto U; ignore eA; } cold state U { ignore eA, eB; } }
machine M { start state S { entry { if ($) { announce eA; } else { announce eB; } } } }
test one [main=M]: { M };
