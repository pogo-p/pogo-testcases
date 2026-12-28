// MCYoYoNoPruning.cfg's world (nodes 1..5, edges {1,2}, {1,5}, {3,4}, {3,5}, {4,5}), and every connected graph of four
// check: max-steps=400 ints=0..5
event eSize: (n: int);

// ids are 1..N; five nodes take MC's edges
init-condition forall (n: Node) :: id(n) >= 1 && (id(n) > 1 ==> exists (m: Node) :: id(m) == id(n) - 1);
init-condition (exists (n: Node) :: id(n) == 5) ==> forall (n: Node, m: Node) :: (m in nbrs(n)) ==
    (Edge(id(n), id(m)) || Edge(id(m), id(n)));
fun Edge(a: int, b: int): bool {
    return (a == 1 && b == 2) || (a == 1 && b == 5) || (a == 3 && b == 4) || (a == 3 && b == 5) || (a == 4 && b == 5);
}
// connected: dist(n) is a path's length from node 1, through a neighbour one closer
pure dist(n: Node): int;
init-condition forall (n: Node) :: (id(n) == 1) == (dist(n) == 0) && dist(n) >= 0;
init-condition forall (n: Node) :: dist(n) > 0 ==> exists (m: Node) :: m in nbrs(n) && dist(m) + 1 == dist(n);

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine MC { start state Init { entry { Run(5); } } }
machine Four { start state Init { entry { Run(4); } } }

// NoNewSource: a node that is a source was one at the start; Liveness (the sources part of Stabilization): in the
// end node 1 is the only source. Rounds go on for ever then (no deadlock, which MCYoYoNoPruning checks): each step is
// hot until node 1 starts another round.
spec Sources observes eSize, eKind {
    var size: int;
    var source: map[Node, bool];
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Electing;
        }
    }
    hot state Electing {
        on eKind do (m: (n: Node, source: bool)) {
            Kind(m.n, m.source);
            if (Stable()) {
                goto Stable;
            }
        }
    }
    hot state Stable {
        on eKind do (m: (n: Node, source: bool)) {
            Kind(m.n, m.source);
            assert Stable(), "a source but node 1";
            if (id(m.n) == 1) {
                goto Round;
            }
        }
    }
    cold state Round {
        on eKind do (m: (n: Node, source: bool)) {
            Kind(m.n, m.source);
            assert Stable(), "a source but node 1";
            goto Stable;
        }
    }
    fun Kind(n: Node, s: bool) {
        assert !s || !(n in source) || source[n], "NoNewSource";
        source[n] = s;
    }
    fun Stable(): bool {
        var n: Node;
        if (sizeof(source) < size) {
            return false;
        }
        foreach (n in keys(source)) {
            if (source[n] != (id(n) == 1)) {
                return false;
            }
        }
        return true;
    }
}

test tcMC [main=MC]: assert Sources in { MC, Node };
test tcFour [main=Four]: assert Sources in { Four, Node };
