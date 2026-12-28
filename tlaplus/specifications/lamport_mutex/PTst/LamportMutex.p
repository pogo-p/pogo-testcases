// MCLamportMutex.cfg's world: three processes, with any distinct ids
// check: exhaustive max-steps=60
// not reached: Proc.Critical on eRelease do (runs keep a channel in order: a release comes before the next request)
// not reached, not counted: Exclusion.Held on eExit do (two in their critical sections)
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}

// Mutex as events show it: a process is inside from its eExit, sent as it enters, to its releases
spec Exclusion observes eExit, eRelease {
    var inside: machine;
    start state Free {
        on eExit do (m: (p: Proc)) {
            inside = m.p;
            goto Held;
        }
        ignore eRelease;
    }
    state Held {
        on eExit do (m: (p: Proc)) { assert false, "two in their critical sections"; }
        on eRelease do (m: (from: Proc, ver: int, req: int)) {
            if (m.from == inside) {
                goto Free;
            }
        }
    }
}

test tcLamportMutex [main=Main]: assert Exclusion in { Main, Proc };
