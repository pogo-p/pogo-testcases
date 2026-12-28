// Barriers.cfg's world with 3 processes, not 6: the lock, the counter, the two gates and the processes
machine Main {
    start state Init {
        entry {
            new Lock(); new Rdv(); new Gate(); new Gate();
            new Proc(); new Proc(); new Proc();
        }
    }
}

// TLA has no fairness, so no liveness to check; this one holds under fair schedules: once a process arrives, the
// barrier opens again
spec Opens observes eArrive, eOpened {
    start cold state Quiet {
        on eArrive goto Waiting;
        ignore eOpened;
    }
    hot state Waiting {
        ignore eArrive;
        on eOpened do (m: (gate: Gate)) {
            if (m.gate == gate2()) {
                goto Quiet;
            }
        }
    }
}

test tcBarriers [main=Main]: assert BSpec, Opens in { Main, Lock, Rdv, Gate, Proc };
