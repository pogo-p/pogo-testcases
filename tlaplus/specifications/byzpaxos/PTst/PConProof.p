// PConProof.cfg's and VoteProof.cfg's world: 3 acceptors, 2 values and ballots 1 to 3 (TLA's 0 to 2), and two
// learners, each the first quorum it hears of
// check: ints=1..3 worlds=40
machine Main {
    start state Init {
        entry {
            new Leader(); new Leader(); new Leader();
            new Acceptor(); new Acceptor(); new Acceptor();
            new Learner(); new Learner();
        }
    }
}
// The same with one acceptor less and a second learner, to disagree with the first
machine Pair {
    start state Init {
        entry {
            new Leader(); new Leader();
            new Acceptor(); new Acceptor();
            new Learner(); new Learner();
        }
    }
}

// Consensus.tla's Inv: at most one value is chosen
spec Consensus observes eLearned {
    var chosen: set[int];
    start state Watching {
        on eLearned do (m: (val: int)) {
            chosen += (m.val);
            assert sizeof(chosen) == 1, "two values learned";
        }
    }
}
// Consensus.tla's Success, PConProof's and VoteProof's Liveness: with no ballot above the last leader's and a quorum
// that answers it, a value is chosen
spec Decided observes eLearned {
    start hot state Undecided {
        on eLearned goto Chosen;
    }
    cold state Chosen {
        ignore eLearned;
    }
}

test tcPCon [main=Main]: assert Consensus, Decided in { Main, Leader, Acceptor, Learner };
test tcPair [main=Pair]: assert Consensus, Decided in { Pair, Leader, Acceptor, Learner };
