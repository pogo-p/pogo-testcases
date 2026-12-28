// LSpec-model's world: three processes, their flags and the turn, which starts at any of them
// check: schedules=1000 max-steps=1000
machine Main {
    start state Init {
        entry {
            new Proc(); new Proc(); new Proc();
            new Flag(); new Flag(); new Flag(); new Flag(); new Flag(); new Flag();
            new Turn();
        }
    }
}

// MutualExclusion as events show it: a process is inside from its eLeave, sent as it enters, to its next write, which
// lowers its c
spec Exclusion observes eLeave, eWrite {
    var inside: Proc;
    start state Free {
        on eLeave do (m: (p: Proc)) {
            inside = m.p;
            goto Held;
        }
        ignore eWrite;
    }
    state Held {
        on eLeave do (m: (p: Proc)) { assert false, "two in their critical sections"; }
        on eWrite do (m: (from: Proc, up: bool)) {
            if (m.from == inside) {
                goto Free;
            }
        }
    }
}

// DeadlockFreedom: once a process looks at the turn (Li1, so it is trying), some process enters, though others may have
// stopped
spec DeadlockFreedom observes eReadTurn, eLeave {
    start cold state Quiet {
        on eReadTurn goto Trying;
        ignore eLeave;
    }
    hot state Trying {
        ignore eReadTurn;
        on eLeave goto Quiet;
    }
}

test tcDijkstraMutex [main=Main]: assert Exclusion, DeadlockFreedom in { Main, Proc, Flag, Turn };
