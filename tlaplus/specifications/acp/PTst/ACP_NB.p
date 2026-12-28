// ACP_NB_TLC.cfg's world: three participants, the coordinator and the timer, any votes and crashes
// check: schedules=200000
// not reached: Participant.Start on eDecision do (all the requests are in before any vote is, and a run keeps that order)
machine Main {
    start state Init {
        entry { new Participant(); new Participant(); new Participant(); new Coordinator(); new Timer(); }
    }
}

// AC1, AC2 and AC3_1, crashed participants' decisions included
spec Safety observes eDecided, eDied, eNoVote {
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
    }
}

// AC5, and so AC3_2: every participant that doesn't crash decides, whoever else does
spec Termination observes eRequest, eDecided, eDied {
    var ended: set[machine]; // participants that decided or died
    start state Quiet {
        on eRequest goto Voting;
        on eDecided do (m: (p: Participant, what: tDecision)) { End(m.p); }
        on eDied do (m: (who: machine, told: set[machine])) { End(m.who); }
    }
    hot state Voting {
        ignore eRequest;
        on eDecided do (m: (p: Participant, what: tDecision)) { End(m.p); }
        on eDied do (m: (who: machine, told: set[machine])) { End(m.who); }
    }
    state Ended { ignore eRequest, eDecided, eDied; }

    fun End(m: machine) {
        if (m != coordinator()) {
            ended += (m);
        }
        if (ended == participants()) {
            goto Ended;
        }
    }
}

test tcAcpNb [main=Main]: assert Safety, Termination in { Main, Participant, Coordinator, Timer };
