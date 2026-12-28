// MCKVsnap.cfg's world: 2 keys, 3 transactions; and 3 keys, 2 transactions
// check: max-steps=300 schedules=3000 ints=0..3
// not reached, not counted: Store.Start on eOpen defer (a run starts the store first)
event eSize: (n: int);
init-condition nkeys() == 2 || nkeys() == 3;

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    new Store();
    while (i < n) {
        new Tx();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Run(3); } } }
machine Two { start state Init { entry { Run(2); } } }

// Termination: every transaction commits or is refused
spec Termination observes eSize, eDone {
    var left: int;
    start cold state Init {
        on eSize do (m: (n: int)) {
            left = m.n;
            goto Running;
        }
    }
    hot state Running {
        on eDone do {
            left = left - 1;
            if (left == 0) {
                goto Ended;
            }
        }
    }
    cold state Ended {
    }
}

// SnapshotIsolation in the commit order: a transaction reads the store as of the commits before it opened (Complete),
// and no commit since wrote a key it writes (NoConf, as FirstCommitter)
spec SnapshotIsolation observes eRead, eWrote {
    var at: map[int, map[int, Tx]]; // the store after each commit
    var top: int;
    start state Watching {
        entry {
            at[0] = default(map[int, Tx]);
        }
        on eRead do (m: (t: Tx, k: int, v: Tx, since: int)) {
            assert m.since in at, "a read of no commit's state";
            if (m.k in at[m.since]) {
                assert m.v == at[m.since][m.k], "a read not of its snapshot";
            } else {
                assert m.v == default(Tx), "a read of a value its snapshot hasn't";
            }
        }
        on eWrote do (m: (k: int, w: Tx, since: int, n: int)) {
            var j: int;
            if (m.n > top) {
                assert m.n == top + 1, "commits out of order";
                at[m.n] = at[top];
                top = m.n;
            }
            j = m.since + 1;
            while (j < m.n) {
                assert !(m.k in at[j]) || !(m.k in at[j - 1]) || at[j][m.k] == at[j - 1][m.k],
                    "a write-write conflict committed";
                assert m.k in at[j] == m.k in at[j - 1], "a write-write conflict committed";
                j = j + 1;
            }
            at[m.n][m.k] = m.w;
        }
    }
}

test tcMC [main=Three]: assert Termination, SnapshotIsolation, FirstCommitter in { Three, Store, Tx };
test tcTwo [main=Two]: assert Termination, SnapshotIsolation, FirstCommitter in { Two, Store, Tx };
