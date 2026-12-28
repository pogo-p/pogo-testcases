// abstract.cfg's world: two threads and the counter
// check: exhaustive
machine Main {
    start state Init {
        entry { new Thread(); new Thread(); new Counter(); }
    }
}

// Both threads are done in the end
spec Termination observes eInc, eIncremented {
    var served: int;
    start hot state Adding {
        ignore eInc;
        on eIncremented do {
            served = served + 1;
            if (served == 2) {
                goto Done;
            }
        }
    }
    state Done {}
}

test tcAbstract [main=Main]: assert Termination in { Main, Thread, Counter };
