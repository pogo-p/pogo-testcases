// MCReachabilityTestAllGraphs.cfg's world: every Succ on 3 nodes. MCReachabilityTestRandomGraphs.cfg's: Succs on 4
// nodes, the first 600 the solver lists rather than 5 at random. As TLC does, Tester evaluates Test on its graph, with
// ExistsPath and ReachableFrom as Reachability.tla defines them, by paths of up to as many nodes as the graph has
// (MCReachabilityTest's LimitedSeq).
// check: exhaustive worlds=600
machine AllGraphs {
    start state Init {
        entry {
            new Node(); new Node(); new Node();
            goto Run;
        }
    }
    state Run { // the pure functions range over the nodes alone
        entry { new Tester(); }
    }
}

machine RandomGraphs {
    start state Init {
        entry {
            new Node(); new Node(); new Node(); new Node();
            goto Run;
        }
    }
    state Run {
        entry { new Tester(); }
    }
}

test tcAllGraphs [main=AllGraphs]: { AllGraphs, Node, Tester };
test tcRandomGraphs [main=RandomGraphs]: { RandomGraphs, Node, Tester };

fun Union(s: set[Node], t: set[Node]): set[Node] {
    var n: Node;
    foreach (n in t) {
        s += (n);
    }
    return s;
}

fun Subset(s: set[Node], t: set[Node]): bool {
    var n: Node;
    foreach (n in s) {
        if (!(n in t)) {
            return false;
        }
    }
    return true;
}

// SUBSET nodes()
fun Subsets(): set[set[Node]] {
    var all: set[set[Node]];
    var more: set[set[Node]];
    var s: set[Node];
    var n: Node;
    all += (default(set[Node]));
    foreach (n in nodes()) {
        more = all;
        foreach (s in all) {
            s += (n);
            more += (s);
        }
        all = more;
    }
    return all;
}

fun IsPathFromTo(p: seq[Node], m: Node, n: Node): bool {
    var i: int;
    if (sizeof(p) == 0 || p[0] != m || p[sizeof(p) - 1] != n) {
        return false;
    }
    while (i < sizeof(p) - 1) {
        if (!(p[i + 1] in succ(p[i]))) {
            return false;
        }
        i = i + 1;
    }
    return true;
}

// Seq(Nodes) up to Cardinality(Nodes) long, as LimitedSeq, but for <<>>, no path
fun Seqs(): set[seq[Node]] {
    var all: set[seq[Node]];
    var last: set[seq[Node]];
    var next: set[seq[Node]];
    var p: seq[Node];
    var q: seq[Node];
    var n: Node;
    var len: int;
    foreach (n in nodes()) {
        p = default(seq[Node]);
        p += (0, n);
        last += (p);
    }
    len = 1;
    while (len <= sizeof(nodes())) {
        foreach (p in last) {
            all += (p);
            foreach (n in nodes()) {
                q = p;
                q += (sizeof(q), n);
                next += (q);
            }
        }
        last = next;
        next = default(set[seq[Node]]);
        len = len + 1;
    }
    return all;
}

// ReachableFrom({m}) per node m: the n with ExistsPath(m, n)
fun ReachFrom(): map[Node, set[Node]] {
    var from: map[Node, set[Node]];
    var all: set[seq[Node]];
    var p: seq[Node];
    var m: Node;
    var n: Node;
    all = Seqs();
    foreach (m in nodes()) {
        from[m] = default(set[Node]);
        foreach (n in nodes()) {
            foreach (p in all) {
                if (IsPathFromTo(p, m, n)) {
                    from[m] += (n);
                }
            }
        }
    }
    return from;
}

fun ReachableFrom(from: map[Node, set[Node]], s: set[Node]): set[Node] {
    var r: set[Node];
    var m: Node;
    foreach (m in s) {
        r = Union(r, from[m]);
    }
    return r;
}

machine Tester {
    start state Start {
        entry {
            var from: map[Node, set[Node]];
            var subsets: set[set[Node]];
            var s: set[Node];
            var t: set[Node];
            var n: Node;
            var closed: bool;
            from = ReachFrom();
            subsets = Subsets();
            assert sizeof(ReachableFrom(from, default(set[Node]))) == 0, "Reachable3";
            foreach (s in subsets) {
                foreach (n in s) {
                    assert n in ReachableFrom(from, s), "Reachable0";
                    assert ReachableFrom(from, s) == ReachableFrom(from, Union(s, succ(n))), "Reachable2";
                }
                foreach (t in subsets) {
                    closed = true;
                    foreach (n in s) {
                        closed = closed && Subset(succ(n), Union(s, t));
                    }
                    if (closed) {
                        assert Union(s, ReachableFrom(from, t)) == ReachableFrom(from, Union(s, t)), "Reachable1";
                    }
                }
            }
            goto Done;
        }
    }
    state Done {}
}
