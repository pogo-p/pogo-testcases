// BlockDagTest.tla as P: BlockDag.tla's operators on DAGs of blocks as funs, and the test's ASSUMEs as a Tester's
// asserts on its concrete DAG dag1. A vertex is (node, round), Genesis (0, 0) for TLA's <<>>; a DAG is its vertex
// set and, per vertex, the vertices it references (Children: edge <<v, c>> is c in refs[v]).
// P differs: OrderSet's CHOOSE, an arbitrary but fixed order, is by round, then node; Linearize's recursion down the
// chain of previous leaders is a loop that collects each leader's segment, then joins them oldest first.

type tV = (node: int, round: int);
type tDag = (vs: set[tV], refs: map[tV, set[tV]]);

fun Genesis(): tV { return (node = 0, round = 0); }

// The test's Leader: 1, 2, 1 for rounds 1..3
fun Leader(r: int): int {
    if (r == 2) {
        return 2;
    }
    return 1;
}

fun LeaderVertex(r: int): tV {
    if (r > 0) {
        return (node = Leader(r), round = r);
    }
    return Genesis();
}

fun IsLeader(v: tV): bool { return LeaderVertex(v.round) == v; }

// SubDag(dag, {v}): v and every vertex it reaches
fun SubDag(dag: tDag, v: tV): tDag {
    var sub: tDag;
    var todo: set[tV];
    var u: tV;
    var c: tV;
    todo += (v);
    while (sizeof(todo) > 0) {
        u = choose(todo);
        todo -= (u);
        if (!(u in sub.vs)) {
            sub.vs += (u);
            sub.refs[u] = default(set[tV]);
            if (u in dag.refs) {
                sub.refs[u] = dag.refs[u];
                foreach (c in dag.refs[u]) {
                    todo += (c);
                }
            }
        }
    }
    return sub;
}

// The leader vertex of the largest round below r; Genesis, a leader of round 0, if none
fun PreviousLeader(dag: tDag, r: int): tV {
    var best: tV;
    var u: tV;
    best = Genesis();
    foreach (u in dag.vs) {
        if (IsLeader(u) && u.round < r && u.round > best.round) {
            best = u;
        }
    }
    return best;
}

// OrderSet: the members of s, by round, then node
fun OrderSet(s: set[tV]): seq[tV] {
    var out: seq[tV];
    var least: tV;
    var u: tV;
    var first: bool;
    while (sizeof(s) > 0) {
        first = true;
        foreach (u in s) {
            if (first || u.round < least.round || u.round == least.round && u.node < least.node) {
                least = u;
                first = false;
            }
        }
        out += (sizeof(out), least);
        s -= (least);
    }
    return out;
}

// Linearize(dag, l): the segments of l and each previous leader in turn, oldest first
fun Linearize(dag: tDag, l: tV): seq[tV] {
    var segments: seq[seq[tV]];
    var dagOfL: tDag;
    var dagOfPrev: tDag;
    var prevL: tV;
    var rest: set[tV];
    var u: tV;
    var segment: seq[tV];
    var out: seq[tV];
    var i: int;
    while (!(sizeof(dag.vs) == 1 && Genesis() in dag.vs)) {
        dagOfL = SubDag(dag, l);
        prevL = PreviousLeader(dagOfL, l.round);
        dagOfPrev = SubDag(dag, prevL);
        rest = default(set[tV]);
        foreach (u in dagOfL.vs) {
            if (!(u in dagOfPrev.vs) && u != l) {
                rest += (u);
            }
        }
        segment = OrderSet(rest);
        segment += (sizeof(segment), l);
        segments += (sizeof(segments), segment);
        dag = dagOfPrev;
        l = prevL;
    }
    i = sizeof(segments) - 1;
    while (i >= 0) {
        foreach (u in segments[i]) {
            out += (sizeof(out), u);
        }
        i = i - 1;
    }
    return out;
}

fun Edge(dag: tDag, v: tV, c: tV): tDag {
    dag.vs += (v);
    dag.vs += (c);
    if (!(v in dag.refs)) {
        dag.refs[v] = default(set[tV]);
    }
    dag.refs[v] += (c);
    return dag;
}

machine Tester {
    start state Start {
        entry {
            var g: tV;
            var v11: tV; var v21: tV; var v12: tV; var v22: tV; var v13: tV; var v23: tV;
            var dag1: tDag;
            var pair: set[tV];
            var mid: set[tV];
            var want: seq[tV];
            var u: tV;
            var nodes: set[int];                // N; R is 1..3, positive (RoundsArePositiveIntegers)
            nodes += (1); nodes += (2);
            g = Genesis();
            v11 = (node = 1, round = 1); v21 = (node = 2, round = 1);
            v12 = (node = 1, round = 2); v22 = (node = 2, round = 2);
            v13 = (node = 1, round = 3); v23 = (node = 2, round = 3);
            assert Leader(1) in nodes && Leader(2) in nodes && Leader(3) in nodes, "LeadersAreNodes";
            assert v12.node == 1 && v12.round == 2, "TestNodeRound";
            assert LeaderVertex(1) == v11 && LeaderVertex(2) == v22 && LeaderVertex(3) == v13, "TestLeaderVertice";
            pair += (v11); pair += (v21);
            assert sizeof(OrderSet(pair)) == 2 && OrderSet(pair)[0] in pair && OrderSet(pair)[1] in pair &&
                OrderSet(pair)[0] != OrderSet(pair)[1], "TestOrderSetPermutation";
            dag1 = Edge(dag1, v11, g); dag1 = Edge(dag1, v21, g);
            dag1 = Edge(dag1, v12, v21); dag1 = Edge(dag1, v22, v11); dag1 = Edge(dag1, v13, v22);
            dag1 = Edge(dag1, v13, v21); dag1 = Edge(dag1, v13, v12); dag1 = Edge(dag1, v23, v22);
            assert PreviousLeader(dag1, 3) == v22, "TestPreviousLeader1";
            assert PreviousLeader(dag1, 2) == v11, "TestPreviousLeader2";
            assert PreviousLeader(dag1, 1) == g, "TestPreviousLeaderBase";
            want += (0, v11); want += (1, v22);
            mid += (v21); mid += (v12);
            foreach (u in OrderSet(mid)) {
                want += (sizeof(want), u);
            }
            want += (sizeof(want), v13);
            assert Linearize(dag1, v13) == want, "TestLinearize";
            goto Done;
        }
    }
    state Done {}
}

Theorem Tested {
    invariant ran: forall (t: Tester) :: t is Start || t is Done;
}

// BlockDagTest.cfg: no fields; TLC evaluates the ASSUMEs, here the Tester's asserts. Its entry reads nothing before
// writing it, so verify runs it, every choose and foreach order, as TLC evaluates them.
Proof BlockDagTest_cfg {
    prove Tested;
}
