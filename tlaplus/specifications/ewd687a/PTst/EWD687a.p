// MCEWD687a.cfg's world: the leader and P1..P3 with its edges; and every graph of three processes
// check: max-steps=400 schedules=10000
// not reached, not counted: Detects.Terminated on eMsg do (no message after termination)

// id(p) numbers the processes 0, 1, ..., the leader 0; four of them take MCEdges: <<0, 1>>, <<1, 2>>, <<2, 1>>,
// <<2, 3>>
pure id(p: Proc): int;
init-condition id(leader()) == 0 && forall (p: Proc, q: Proc) :: id(p) == id(q) ==> p == q;
init-condition forall (p: Proc) :: id(p) > 0 ==> exists (q: Proc) :: id(q) == id(p) - 1;
init-condition (exists (p: Proc) :: id(p) == 3) ==> forall (p: Proc, q: Proc) :: (q in outs(p)) ==
    ((id(p) == 0 && id(q) == 1) || (id(p) == 1 && id(q) == 2) || (id(p) == 2 && id(q) == 1) ||
    (id(p) == 2 && id(q) == 3));

fun Run(n: int) {
    var i: int;
    while (i < n) {
        new Proc();
        i = i + 1;
    }
}
machine MC { start state Init { entry { Run(4); } } }
machine Three { start state Init { entry { Run(3); } } }
init-condition forall (p: Proc) :: 0 <= id(p) && id(p) < 4;

// CountersConsistent: per edge, sentUnacked = rcvdUnacked + acks + msgs, counting what is in flight
spec Counters observes eMsg, eGotMsg, eAck, eGotAck {
    var sentU: map[Proc, map[Proc, int]];
    var rcvdU: map[Proc, map[Proc, int]];
    var msgs: map[Proc, map[Proc, int]];
    var acks: map[Proc, map[Proc, int]];
    start state Watching {
        on eMsg do (m: (p: Proc, q: Proc, sentUnacked: int)) {
            Touch(m.p, m.q);
            msgs[m.p][m.q] = msgs[m.p][m.q] + 1;
            sentU[m.p][m.q] = m.sentUnacked;
            Check(m.p, m.q);
        }
        on eGotMsg do (m: (p: Proc, q: Proc, rcvdUnacked: int)) {
            Touch(m.p, m.q);
            msgs[m.p][m.q] = msgs[m.p][m.q] - 1;
            rcvdU[m.p][m.q] = m.rcvdUnacked;
            Check(m.p, m.q);
        }
        on eAck do (m: (p: Proc, q: Proc, rcvdUnacked: int)) {
            Touch(m.p, m.q);
            acks[m.p][m.q] = acks[m.p][m.q] + 1;
            rcvdU[m.p][m.q] = m.rcvdUnacked;
            Check(m.p, m.q);
        }
        on eGotAck do (m: (p: Proc, q: Proc, sentUnacked: int)) {
            Touch(m.p, m.q);
            acks[m.p][m.q] = acks[m.p][m.q] - 1;
            sentU[m.p][m.q] = m.sentUnacked;
            Check(m.p, m.q);
        }
    }
    fun Touch(p: Proc, q: Proc) {
        if (!(p in msgs)) {
            sentU[p] = default(map[Proc, int]);
            rcvdU[p] = default(map[Proc, int]);
            msgs[p] = default(map[Proc, int]);
            acks[p] = default(map[Proc, int]);
        }
        if (!(q in msgs[p])) {
            sentU[p][q] = 0;
            rcvdU[p][q] = 0;
            msgs[p][q] = 0;
            acks[p][q] = 0;
        }
    }
    fun Check(p: Proc, q: Proc) {
        assert msgs[p][q] >= 0 && acks[p][q] >= 0 && rcvdU[p][q] >= 0, "a negative counter";
        assert sentU[p][q] == rcvdU[p][q] + acks[p][q] + msgs[p][q], "CountersConsistent";
    }
}

// TreeWithRoot and DT1Inv: the upEdges form a tree rooted in the leader, of processes that aren't neutral; and once
// the leader is neutral, all are. A process not started yet is in its initial state.
spec Tree observes eState {
    var neutral: map[Proc, bool];
    var parent: map[Proc, Proc];
    start state Watching {
        on eState do (m: (n: Proc, active: bool, neutral: bool, parent: Proc)) {
            var p: Proc;
            var up: Proc;
            var i: int;
            neutral[m.n] = m.neutral;
            parent[m.n] = m.parent;
            foreach (p in keys(parent)) {
                if (parent[p] != default(Proc)) {
                    assert !neutral[p], "a neutral process in the tree";
                    up = p;
                    i = 0;
                    while (up != leader() && i <= sizeof(parent)) {
                        assert up in parent && parent[up] != default(Proc), "a tree path that doesn't reach the leader";
                        up = parent[up];
                        i = i + 1;
                    }
                    assert up == leader(), "a cycle of upEdges";
                }
            }
            if (leader() in neutral && neutral[leader()]) {
                foreach (p in keys(neutral)) {
                    assert neutral[p], "DT1Inv";
                }
            }
        }
    }
}

// DT2: once the computation has terminated (all idle, no message in flight), the leader comes to be neutral
spec Detects observes eState, eMsg, eGotMsg {
    var active: map[Proc, bool];
    var msgs: int;
    start cold state Running {
        on eState do (m: (n: Proc, active: bool, neutral: bool, parent: Proc)) {
            active[m.n] = m.active;
            if (m.n == leader() && m.neutral) {
                goto Done;
            }
            if (Terminated()) {
                goto Terminated;
            }
        }
        on eMsg do {
            msgs = msgs + 1;
        }
        on eGotMsg do {
            msgs = msgs - 1;
        }
    }
    hot state Terminated {
        on eState do (m: (n: Proc, active: bool, neutral: bool, parent: Proc)) {
            assert !m.active, "a process woke after termination";
            if (m.n == leader() && m.neutral) {
                goto Done;
            }
        }
        on eMsg do {
            assert false, "a message after termination";
        }
    }
    cold state Done {
        ignore eState, eMsg, eGotMsg;
    }
    // a process not started yet is in its initial state: only the leader is active
    fun Terminated(): bool {
        var p: Proc;
        if (msgs > 0 || !(leader() in active)) {
            return false;
        }
        foreach (p in keys(active)) {
            if (active[p]) {
                return false;
            }
        }
        return true;
    }
}

test tcMC [main=MC]: assert Counters, Tree, Detects in { MC, Proc };
test tcThree [main=Three]: assert Counters, Tree, Detects in { Three, Proc };
