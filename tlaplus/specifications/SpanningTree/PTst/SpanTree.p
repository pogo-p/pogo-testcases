// SpanTree.cfg's world (n1..n5, root n1, its seven edges) and SpanTreeTest4Nodes.cfg's: every graph of four nodes
// check: max-steps=300 ints=0..5
// not reached, not counted: Converges.Converged on eReached do (a change once the tree is built)
event eSize: (n: int);

// ids are 1..N, the root 1; five nodes take SpanTree.cfg's edges
pure id(n: Node): int;
init-condition id(root()) == 1 && forall (n: Node, m: Node) :: id(n) == id(m) ==> n == m;
init-condition forall (n: Node) :: id(n) >= 1 && (id(n) > 1 ==> exists (m: Node) :: id(m) == id(n) - 1);
init-condition (exists (n: Node) :: id(n) == 5) ==> forall (n: Node, m: Node) :: (m in nbrs(n)) ==
    (Edge(id(n), id(m)) || Edge(id(m), id(n)));
fun Edge(a: int, b: int): bool {
    return (a == 1 && b == 2) || (a == 1 && b == 3) || (a == 2 && b == 3) || (a == 2 && b == 4) ||
        (a == 3 && b == 4) || (a == 3 && b == 5) || (a == 4 && b == 5);
}

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine Five { start state Init { entry { Run(5); } } }
machine Four { start state Init { entry { Run(4); } } }

// Liveness and Safety: in the end every node the root's component holds is reached at its distance, with a mom one
// closer, and the rest never are; no distance is ever below the true one
spec Converges observes eSize, eReached {
    var size: int;
    var dist: map[Node, int];
    var mom: map[Node, Node];
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Building;
        }
    }
    hot state Building {
        on eReached do (m: (n: Node, dist: int, mom: Node)) {
            var bfs: map[Node, int];
            dist[m.n] = m.dist;
            mom[m.n] = m.mom;
            bfs = Bfs();
            assert m.n in bfs && bfs[m.n] <= m.dist, "a distance below the true one";
            if (Built(bfs)) {
                goto Converged;
            }
        }
    }
    cold state Converged {
        on eReached do {
            assert false, "a change once the tree was built";
        }
    }
    // the root's distance to each node it reaches, over the first size node ids
    fun Bfs(): map[Node, int] {
        var d: map[Node, int];
        var level: set[Node];
        var next: set[Node];
        var n: Node;
        var k: Node;
        var i: int;
        d[root()] = 0;
        level += (root());
        while (sizeof(level) > 0) {
            i = i + 1;
            next = default(set[Node]);
            foreach (n in level) {
                foreach (k in nbrs(n)) {
                    if (!(k in d)) {
                        d[k] = i;
                        next += (k);
                    }
                }
            }
            level = next;
        }
        return d;
    }
    fun Built(bfs: map[Node, int]): bool {
        var n: Node;
        foreach (n in keys(bfs)) {
            if (!(n in dist) || dist[n] != bfs[n]) {
                return false;
            }
            if (n != root() && !(mom[n] in nbrs(n) && bfs[mom[n]] == bfs[n] - 1)) {
                return false;
            }
        }
        return true;
    }
}

test tcSpanTree [main=Five]: assert Converges in { Five, Node };
test tcSpanTreeTest4Nodes [main=Four]: assert Converges in { Four, Node };
