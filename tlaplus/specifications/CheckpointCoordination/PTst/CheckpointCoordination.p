// MCCheckpointCoordination.cfg's world: three nodes, Majority = 2
// check: max-steps=400 schedules=5000
init-condition M() == 2;

machine Main {
    start state Init {
        entry {
            new Node();
            new Node();
            new Node();
            new Rsl();
        }
    }
}

// SafetyInvariant over what nodes announce (the replicated logs are one, so they never conflict)
spec Safety observes eState, eTimeoutAt {
    var leader: map[machine, bool];
    var has: map[machine, bool];
    var lnode: map[machine, machine];
    var lcounter: map[machine, int];
    var can: map[machine, bool];
    var taking: map[machine, bool];
    var timeout: int;
    start state Watching {
        entry {
            timeout = 1;
        }
        on eState do (s: (n: Node, leader: bool, has: bool, lnode: machine, lcounter: int, can: bool, taking: bool)) {
            leader[s.n] = s.leader;
            has[s.n] = s.has;
            lnode[s.n] = s.lnode;
            lcounter[s.n] = s.lcounter;
            can[s.n] = s.can;
            taking[s.n] = s.taking;
            Check();
        }
        on eTimeoutAt do (t: (t: int)) {
            timeout = t.t;
            Check();
        }
    }
    fun Check() {
        var n: machine;
        var l: machine;
        var c: machine;
        var t: machine;
        foreach (n in keys(can)) {
            assert !taking[n] || can[n], "taking a checkpoint it can't take";
            if (can[n]) {
                assert has[n] && lnode[n] == n && lcounter[n] >= timeout, "can take a checkpoint without a lease";
                assert !leader[n], "the leader can take a checkpoint";
                if (c != default(machine)) {
                    assert false, "two nodes can take a checkpoint";
                }
                c = n;
            }
            if (taking[n]) {
                if (t != default(machine)) {
                    assert false, "two nodes take a checkpoint";
                }
                t = n;
            }
            if (leader[n]) {
                l = n;
            }
        }
        if (l != default(machine) && c != default(machine)) {
            assert has[l] && lnode[l] == c, "a node can take a checkpoint the leader doesn't know of";
        }
    }
}

test tcCheckpointCoordination [main=Main]: assert Safety in { Main, Node, Rsl };
