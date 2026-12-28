// FastPaxos.cfg's world: 4 replicas, fast quorums of 3, and 2 clients whose values collide or not
// check: ints=1..3 schedules=5000
// not reached: Acceptor.Idle on eAccept do (the coordinator sent it eAny first, and a run keeps their order)
machine Main {
    start state Init {
        entry {
            new Coordinator();
            new Acceptor(); new Acceptor(); new Acceptor(); new Acceptor();
            new Client(); new Client();
            new Learner();
        }
    }
}
// A replica less, all 3 a fast quorum, and a second learner to disagree with the first
machine Pair {
    start state Init {
        entry {
            new Coordinator();
            new Acceptor(); new Acceptor(); new Acceptor();
            new Client(); new Client();
            new Learner(); new Learner();
        }
    }
}

// PROPERTY PaxosConsistency: a decision never changes. Also that a client proposed it
spec Consistency observes ePropose, eLearned {
    var proposed: set[int];
    var learned: set[int];
    start state Watching {
        on ePropose do (m: (val: int)) { proposed += (m.val); }
        on eLearned do (m: (val: int)) {
            learned += (m.val);
            assert sizeof(learned) == 1, "two values learned";
            assert m.val in proposed, "learned a value nobody proposed";
        }
    }
}

test tcFastPaxos [main=Main]: assert Consistency in { Main, Coordinator, Acceptor, Client, Learner };
test tcPair [main=Pair]: assert Consistency in { Pair, Coordinator, Acceptor, Client, Learner };
