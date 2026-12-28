// bad.cfg's world: two threads and the counter. Without AbstractSpec, which fails here as it does in the proof
// check: exhaustive
machine Main {
    start state Init {
        entry { new Thread(); new Thread(); new Counter(); }
    }
}

// Both threads are done in the end, the last having stored 2 or, an update lost, 1
spec Termination observes eStored {
    var served: int;
    start hot state Adding {
        on eStored do (m: (by: Thread, val: int)) {
            served = served + 1;
            assert m.val == 1 || m.val == served, "a count no thread got to";
            if (served == 2) {
                goto Done;
            }
        }
    }
    state Done {}
}

test tcBad [main=Main]: assert Termination in { Main, Thread, Counter };
