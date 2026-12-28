// TLCSailfish1.cfg's world (n1 Byzantine, n2, n3; quorums the sets with n3 and another; GST 3) and TLCSailfish2.cfg's
// (n1 Byzantine, n2..n4; quorums of 3, blocking sets of 2; GST 6); rounds 1..5, leaders n1, n2, ... in turn
// Neither world catches a dropped GST guard, as TLC's doesn't: in the first every quorum has leader(3), in the second
// GST 6 leaves Liveness vacuous.
// check: ints=0..6 max-steps=600 schedules=300
pure sub(s: set[machine]): bool = forall (m: machine) :: m in s ==> m in nodes();
init-condition maxRound() == 5 && leader(1) is Byzantine && leader(2) is Node && leader(3) is Node &&
    leader(2) != leader(3);
init-condition sizeof(nodes()) == 3 ==> gst() == 3 && leader(4) == leader(1) && leader(5) == leader(2) &&
    (forall (q: set[machine]) :: isQuorum(q) == (sub(q) && leader(3) in q && (leader(1) in q || leader(2) in q))) &&
    (forall (b: set[machine]) :: isBlocking(b) == (sub(b) && leader(3) in b));
init-condition sizeof(nodes()) == 4 ==> gst() == 6 && leader(4) is Node && leader(4) != leader(2) &&
    leader(4) != leader(3) && leader(5) == leader(1) &&
    (forall (q: set[machine]) :: isQuorum(q) == (sub(q) && sizeof(q) >= 3)) &&
    (forall (b: set[machine]) :: isBlocking(b) == (sub(b) && sizeof(b) >= 2));

machine Three {
    start state Init {
        entry {
            new Byzantine(); new Node(); new Node();
        }
    }
}
machine Four {
    start state Init {
        entry {
            new Byzantine(); new Node(); new Node(); new Node();
        }
    }
}

// Agreement: every two logs, each as last told, are prefixes of one another
spec Agreement observes eLog {
    var logs: map[machine, seq[tV]];
    start state Watching {
        on eLog do (m: (node: machine, round: int, log: seq[tV])) {
            var n: machine;
            var i: int;
            logs[m.node] = m.log;
            foreach (n in keys(logs)) {
                i = 0;
                while (i < sizeof(logs[n]) && i < sizeof(m.log)) {
                    assert logs[n][i] == m.log[i], "two logs disagree";
                    i = i + 1;
                }
            }
        }
    }
}

// Liveness: a node in round r+2 or later has logged the leader vertex of a round r after GST with a correct leader
spec Liveness observes eLog {
    start state Watching {
        on eLog do (m: (node: machine, round: int, log: seq[tV])) {
            var r: int;
            var x: tV;
            var found: bool;
            r = 1;
            while (r <= maxRound()) {
                if (r >= gst() && leader(r) is Node && r + 2 <= m.round) {
                    found = false;
                    foreach (x in m.log) {
                        if (x == leaderV(r)) {
                            found = true;
                        }
                    }
                    assert found, "a leader vertex after GST not logged";
                }
                r = r + 1;
            }
        }
    }
}

test tcSailfish1 [main=Three]: assert Dag, Agreement, Liveness in { Three, Node, Byzantine };
test tcSailfish2 [main=Four]: assert Dag, Agreement, Liveness in { Four, Node, Byzantine };
