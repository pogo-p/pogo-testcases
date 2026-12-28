// MCReachable.cfg's world, wider: every graph of 3 nodes and each root, where TLC takes one graph of 4
// check: exhaustive
event eNodes: (nodes: set[Node]);

machine Main {
    start state Init {
        entry {
            var nodes: set[Node];
            var i: int;
            while (i < 3) {
                nodes += (new Node());
                i = i + 1;
            }
            announce eNodes, (nodes = nodes,);
            goto Run;
        }
    }
    state Run { // the pure functions range over the nodes alone
        entry { new Misra(); }
    }
}

// Termination, and PartialCorrectness against a search of the graph: once Done, marked is what the root reaches,
// and so is rf(rootSet(), n)
spec Correct observes eNodes, eDone {
    var nodes: set[Node];
    start cold state Init {
        on eNodes do (m: (nodes: set[Node])) {
            nodes = m.nodes;
            goto Waiting;
        }
    }
    hot state Waiting {
        on eDone do (m: (marked: set[Node])) {
            var reach: set[Node];
            var grew: bool;
            var n: Node;
            var k: Node;
            reach += (root());
            grew = true;
            while (grew) {
                grew = false;
                foreach (n in nodes) {
                    foreach (k in succ(n)) {
                        if (n in reach && !(k in reach)) {
                            reach += (k);
                            grew = true;
                        }
                    }
                }
            }
            assert m.marked == reach, format("marked {0} is not Reachable {1}", m.marked, reach);
            foreach (n in nodes) {
                assert rf(rootSet(), n) == (n in reach), format("rf(rootSet(), {0}) is not Reachable", n);
            }
            goto Finished;
        }
    }
    cold state Finished {}
}

test tcMCReachable [main=Main]: assert Correct in { Main, Node, Misra };
