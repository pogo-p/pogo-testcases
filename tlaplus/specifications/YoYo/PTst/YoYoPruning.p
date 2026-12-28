// MCYoYoPruning.cfg's world (nodes 1..5, edges {1,2}, {1,5}, {3,4}, {3,5}, {4,5}); YoYoAllGraphs.cfg's, smaller:
// every connected graph of four nodes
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

// Liveness and FinishIffTerminated: node 1 comes to lead and the rest to be inactive, and nothing happens after;
// a run that stops short of that is a deadlock. (Not NoNewSource: pruning a node's last incoming edge makes it one.)
spec Termination observes eSize, eInactive, eLeader, eDown, eUp {
    var size: int;
    var done: int; // nodes inactive or leading
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Electing;
        }
    }
    hot state Electing {
        ignore eDown, eUp;
        on eInactive do (m: (n: Node)) {
            assert id(m.n) != 1, "node 1 inactive";
            Done();
        }
        on eLeader do (m: (n: Node)) {
            assert id(m.n) == 1, "a leader but node 1";
            Done();
        }
    }
    cold state Terminated { // any event now is a step after termination
    }
    fun Done() {
        done = done + 1;
        if (done == size) {
            goto Terminated;
        }
    }
}

test tcMC [main=MC]: assert Termination in { MC, Node };
test tcFour [main=Four]: assert Termination in { Four, Node };
