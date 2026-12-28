// MCEcho.cfg's world (three nodes, all neighbours), and every connected graph of three and four nodes
// check: exhaustive max-steps=200
event eSize: (n: int);

// connected: dist(n) is a path's length from the initiator, through a neighbour one closer
pure dist(n: Node): int;
init-condition dist(initiator()) == 0;
init-condition forall (n: Node) :: n != initiator() ==>
    dist(n) > 0 && exists (m: Node) :: m in nbrs(n) && dist(m) + 1 == dist(n);

fun Run(n: int) {
    var i: int;
    announce eSize, (n = n,);
    while (i < n) {
        new Node();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Run(3); } } }
machine Four { start state Init { entry { Run(4); } } }

// Termination, ParentChild and AncestorProperties: all nodes come to be done; then a node's children are just the
// nodes whose parent it is, and every node's parent links lead to the initiator, without a cycle
spec Tree observes eSize, eDone {
    var size: int;
    var parent: map[Node, Node];
    var children: map[Node, set[Node]];
    start cold state Init {
        on eSize do (m: (n: int)) {
            size = m.n;
            goto Running;
        }
    }
    hot state Running {
        on eDone do (m: (n: Node, parent: Node, children: set[Node])) {
            parent[m.n] = m.parent;
            children[m.n] = m.children;
            if (sizeof(parent) == size) {
                Check();
                goto Finished;
            }
        }
    }
    cold state Finished {
    }
    fun Check() {
        var n: Node;
        var m: Node;
        var up: Node;
        var i: int;
        foreach (n in keys(parent)) {
            foreach (m in keys(parent)) {
                assert (n in children[m]) == (parent[n] == m), "ParentChild";
            }
            up = n;
            i = 0;
            while (up != initiator() && i < size) {
                up = parent[up];
                i = i + 1;
            }
            assert up == initiator(), "AncestorProperties: a node the initiator isn't an ancestor of";
        }
    }
}

test tcThree [main=Three]: assert Tree in { Three, Node };
test tcFour [main=Four]: assert Tree in { Four, Node };
