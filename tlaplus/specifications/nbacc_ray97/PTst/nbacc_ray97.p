// nbacc_ray97.cfg's world: two processes, any votes, crashes and suspicions
// check: exhaustive
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Detector(); }
    }
}

spec Validity observes eDecided {
    start state Watching {
        on eDecided do (m: (p: Proc, commit: bool)) {
            var p: machine;
            if (m.commit) {
                foreach (p in procs()) {
                    assert votesYes(p as Proc), "committed over a NO";
                }
            }
        }
    }
}

// NonTriv's ground: if none crashes, every process decides, and commits if all vote YES and none is suspected
spec Progress observes eVote, eSuspect, eDecided, eCrashed {
    var decided: set[machine];
    var suspected: bool;
    start state Quiet {
        on eVote goto Voting;
        on eSuspect do { suspected = true; }
        ignore eDecided, eCrashed;
    }
    hot state Voting {
        ignore eVote;
        on eSuspect do { suspected = true; }
        on eDecided do (m: (p: Proc, commit: bool)) {
            var p: machine;
            var no: bool;
            foreach (p in procs()) {
                no = no || !votesYes(p as Proc);
            }
            assert m.commit || no || suspected, "aborted for nothing";
            decided += (m.p);
            if (decided == procs()) {
                goto Ended;
            }
        }
        on eCrashed goto Ended;
    }
    state Ended { ignore eVote, eSuspect, eDecided, eCrashed; }
}

test tcNbaccRay97 [main=Main]: assert Validity, Progress in { Main, Proc, Detector };
