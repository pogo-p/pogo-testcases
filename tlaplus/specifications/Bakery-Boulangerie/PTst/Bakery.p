// MCBakery.cfg's world: two processes and their registers, numbers from 0 to 2 (MaxNat) as flickers and picks
// check: ints=1..2 pct=4 schedules=2000 max-steps=600
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Flag(); new Flag(); new Num(); new Num(); }
    }
}

// MutualExclusion as events show it: a process is inside from its eExit, sent as it enters, to its next write, which
// is to its number
spec Exclusion observes eExit, eWriteNum {
    var inside: Proc;
    start state Free {
        on eExit do (m: (p: Proc)) {
            inside = m.p;
            goto Held;
        }
        ignore eWriteNum;
    }
    state Held {
        on eExit do (m: (p: Proc)) { assert false, "two in their critical sections"; }
        on eWriteNum do (m: (from: Proc, v: int)) {
            if (m.from == inside) {
                goto Free;
            }
        }
    }
}

test tcBakery [main=Main]: assert Exclusion in { Main, Proc, Flag, Num };
