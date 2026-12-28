// nbacg_guer01.cfg's world: three processes, any votes, suspicions and crashes
// check: worlds=40
machine Main {
    start state Init {
        entry { new Proc(); new Proc(); new Proc(); }
    }
}

// AgrrLtl, AbortValidityLtl, CommitValidityLtl
spec Decisions observes eDecided {
    var committed: bool;
    var aborted: bool;
    start state Watching {
        on eDecided do (m: (p: Proc, commit: bool)) {
            if (m.commit) {
                committed = true;
                assert !reason(), "committed over a NO or a suspicion";
            } else {
                aborted = true;
                assert reason(), "aborted for nothing";
            }
            assert !(committed && aborted), "two decisions";
        }
    }

    fun reason(): bool {
        var p: machine;
        foreach (p in procs()) {
            if (!votesYes(p as Proc) || suspects(p as Proc)) {
                return true;
            }
        }
        return false;
    }
}

// TerminationLtl: if no process crashes or suspects a failure, every process decides
spec Termination observes eVote, eDecided, eCrashed {
    var decided: set[machine];
    start state Quiet {
        on eVote goto Voting;
        on eDecided goto Ended; // a suspicion
        on eCrashed goto Ended;
    }
    hot state Voting {
        ignore eVote;
        on eDecided do (m: (p: Proc, commit: bool)) {
            decided += (m.p);
            if (suspects(m.p) || decided == procs()) {
                goto Ended;
            }
        }
        on eCrashed goto Ended;
    }
    state Ended { ignore eVote, eDecided, eCrashed; }
}

test tcNbacgGuer01 [main=Main]: assert Decisions, Termination in { Main, Proc };
