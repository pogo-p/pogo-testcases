// good.cfg's world: two threads, the counter and the lock
// check: exhaustive
machine Main {
    start state Init {
        entry { new Thread(); new Thread(); new Counter(); new Lock(); }
    }
}

// Both threads are done in the end and neither update is lost
spec Termination observes eStored {
    var served: int;
    start hot state Adding {
        on eStored do (m: (by: Thread, val: int)) {
            served = served + 1;
            assert m.val == served, "an update was lost";
            if (served == 2) {
                goto Done;
            }
        }
    }
    state Done {}
}

test tcGood [main=Main]: assert Termination, AbstractSpec, BadSpec in { Main, Thread, Counter, Lock };
