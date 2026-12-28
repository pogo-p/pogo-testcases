// Paxos.cfg's world with a replica and a value less: 3 acceptors, 2 values, ballots 1 and 2, with a learner
// check: ints=1..2 worlds=40
machine Main {
    start state Init {
        entry {
            new Proposer(); new Proposer();
            new Acceptor(); new Acceptor(); new Acceptor();
            new Learner();
        }
    }
}
// The same with one acceptor less and a second learner, to disagree with the first
machine Pair {
    start state Init {
        entry {
            new Proposer(); new Proposer();
            new Acceptor(); new Acceptor();
            new Learner(); new Learner();
        }
    }
}

// PROPERTY PaxosConsistency: a decision never changes
spec Consistency observes eLearned {
    var chosen: set[int];
    start state Watching {
        on eLearned do (m: (val: int)) {
            chosen += (m.val);
            assert sizeof(chosen) == 1, "two values learned";
        }
    }
}

test tcPaxos [main=Main]: assert Consistency in { Main, Proposer, Acceptor, Learner };
test tcPair [main=Pair]: assert Consistency in { Pair, Proposer, Acceptor, Learner };
