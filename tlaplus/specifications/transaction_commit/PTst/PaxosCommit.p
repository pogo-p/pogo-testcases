// PaxosCommit.cfg's world is 13 machines, and check lists sets of at most 9 for PaxosCommit.p's pairs of quorums. So two
// smaller ones: one RM's instance with ballots 1 and 2 and 3 acceptors, and 2 RMs with a ballot and an acceptor each.
// check: ints=1..2
machine Instance {
    start state Init {
        entry {
            new TM();
            new RM();
            new Leader(); new Leader();
            new Acceptor(); new Acceptor(); new Acceptor();
        }
    }
}
machine Commit {
    start state Init {
        entry {
            new TM();
            new RM(); new RM();
            new Leader(); new Leader();
            new Acceptor(); new Acceptor();
        }
    }
}

test tcInstance [main=Instance]: { Instance, RM, Leader, Acceptor, TM };
test tcCommit [main=Commit]: { Commit, RM, Leader, Acceptor, TM };
