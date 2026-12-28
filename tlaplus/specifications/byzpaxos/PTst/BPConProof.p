// BPConProof.cfg's world: 3 good acceptors and a fake, two leaders (ballots 1 and 2), values 1 and 2, its quorums;
// two learners, each the first ByzQuorum of 2b's it hears of
// check: ints=0..4
machine Main {
    start state Init {
        entry {
            new Leader(); new Leader();
            new Acceptor(); new Acceptor(); new Acceptor();
            new FakeAcceptor();
            new Learner(); new Learner();
        }
    }
}

// The cfg's quorums: any 3 of the 4 acceptors (and all 4), any 2
init-condition forall (q: set[machine]) :: isByzQuorum(q) == (sizeof(q) >= 3 &&
    forall (a: machine) :: a in q ==> a is Acceptor || a is FakeAcceptor);
init-condition forall (q: set[machine]) :: isWeakQuorum(q) == (sizeof(q) >= 2 &&
    forall (a: machine) :: a in q ==> a is Acceptor || a is FakeAcceptor);

// Values v1, v2 as 1, 2, alternating per 1c and per field of a fake's message, which also cycles its ballot and c
init-condition forall (l: Leader, k: int) :: offer(l, k) == 1 + (ballot(l) + k) % 2;
init-condition forall (l: Leader, k: int) :: fromOf(l, k) == k % ballot(l);
init-condition forall (f: FakeAcceptor, k: int, i: int) :: junk(f, k, i) == 1 + (k + i) % 3;
init-condition offers() == 3;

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

test tcBPCon [main=Main]: assert Consensus in { Main, Leader, Acceptor, FakeAcceptor, Learner };
