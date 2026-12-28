// MC_HDiskSynod.cfg's world with a process less: 2 processes, 3 disks, ballots up to 4 and two inputs
// check: ints=1..4 worlds=200 schedules=100000 max-steps=400
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Disk(); new Disk(); new Disk(); }
    }
}

// Synod.tla, what the algorithm implements: every output is the value chosen by the first, and some process's input
spec Synod observes eInput, eOutput {
    var allInput: set[int];
    var chosen: set[int];
    start state Watching {
        on eInput do (m: (p: Proc, v: int)) { allInput += (m.v); }
        on eOutput do (m: (p: Proc, v: int)) {
            assert m.v in allInput, "nobody's input";
            chosen += (m.v);
            assert sizeof(chosen) == 1, "two outputs";
        }
    }
}

test tcDiskSynod [main=Main]: assert Synod in { Main, Proc, Disk };
