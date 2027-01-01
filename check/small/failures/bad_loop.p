// A loop that never ends, in one step and by gotos.
// want: loop: BUG L(1) runs
// want: gotos: BUG G(1) runs
machine L { start state S { entry { while (true) { } } } }
machine G { start state S { entry { goto T; } } state T { entry { goto S; } } }
test loop [main=L]: { L };
test gotos [main=G]: { G };
