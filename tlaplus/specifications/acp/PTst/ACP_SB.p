// ACP_SB_TLC.cfg's world: three participants and the coordinator, any votes and crashes
// check: schedules=100000
// not reached: Participant.Start on eDecision do (the coordinator sent it eRequest first, and a run keeps their order)
machine Main {
    start state Init {
        entry { new Participant(); new Participant(); new Participant(); new Coordinator(); }
    }
}

// AC1, AC2 and AC3_1, crashed participants' decisions included
spec Safety observes eDecided, eDied, eNoVote, eNoRequest {
    var committed: bool;
    var aborted: bool;
    var crashed: bool;
    start state Watching {
        on eDecided do (m: (p: Participant, what: tDecision)) {
            var p: machine;
            var no: bool;
            foreach (p in participants()) {
                no = no || !votesYes(p as Participant);
            }
            if (m.what == COMMIT) {
                committed = true;
                assert !no, "committed over a NO";
            } else {
                aborted = true;
                assert no || crashed, "aborted for nothing";
            }
            assert !(committed && aborted), "two decisions";
        }
        on eDied do { crashed = true; }
        on eNoVote do { crashed = true; } // sent by one that is dying
        on eNoRequest do { crashed = true; }
    }
}

// AC3_2: if no machine crashes, every participant decides
spec Termination observes eVote, eDecided, eDied {
    var decided: set[machine];
    start state Quiet {
        on eVote goto Voting;
        on eDied goto Ended;
        on eDecided goto Ended; // not asked, by a coordinator that is dying
    }
    hot state Voting {
        ignore eVote;
        on eDecided do (m: (p: Participant, what: tDecision)) {
            decided += (m.p);
            if (decided == participants()) {
                goto Ended;
            }
        }
        on eDied goto Ended;
    }
    state Ended { ignore eVote, eDecided, eDied; }
}

test tcAcpSb [main=Main]: assert Safety, Termination in { Main, Participant, Coordinator };
