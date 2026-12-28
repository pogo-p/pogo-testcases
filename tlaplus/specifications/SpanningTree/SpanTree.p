// SpanTree.tla as P: a Node machine per node, learning its distance to the root and pointing (mom) at the neighbour
// it came from. TLA's Update reads a neighbour's dist; here a node sends its distance to every neighbour (eDist) when
// it is first reached or its distance drops, and takes a smaller one plus 1 with the sender as mom. TLA's start (dist =
// MaxCardinality, mom = n) is reached = false. TLA may pick any d in between; P takes the smallest, which is one of
// TLA's choices. Nodes announce their distance and mom for PTst.

event eDist: (from: Node, d: int);
event eReached: (n: Node, dist: int, mom: Node);

// The graph: undirected edges between nodes
pure root(): Node;
pure nbrs(n: Node): set[Node];
init-condition root() is Node;
init-condition forall (n: Node) :: !(default(Node) in nbrs(n));
init-condition forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m));

machine Node {
    var reached: bool;
    var dist: int;
    var mom: Node;

    start state Start {
        entry {
            reached = false;
            dist = 0;
            mom = default(Node);
            if (this == root()) {
                Reach(0, this);
            }
            goto Running;
        }
    }
    state Running {
        on eDist do (p: (from: Node, d: int)) { // Update: a shorter path through the sender
            if (!reached || p.d + 1 < dist) {
                Reach(p.d + 1, p.from);
            }
        }
    }

    fun Reach(d: int, m: Node) {
        var k: Node;
        reached = true;
        dist = d;
        mom = m;
        announce eReached, (n = this, dist = dist, mom = mom);
        foreach (k in nbrs(this)) {
            send k, eDist, (from = this, d = dist);
        }
    }
}

Lemma graph {
    invariant root_node: root() is Node;
    invariant no_null: forall (n: Node) :: !(default(Node) in nbrs(n));
    invariant symmetric: forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m));
}
// TypeOK: mom a node and dist a natural, for the nodes reached; the distances messages carry too
Theorem TypeOK {
    invariant to_node: forall (e: eDist, n: machine) :: sent e && e targets n ==> n is Node;
    invariant to_nbr: forall (e: eDist, n: Node) :: sent e && e targets n ==> n in nbrs(e.from);
    invariant msg_nat: forall (e: eDist) :: sent e ==> e.from is Node && 0 <= e.d;
    invariant dist_nat: forall (n: Node) :: !(n is Start) && n.reached ==> 0 <= n.dist && n.mom is Node;
}
// Safety's PostCondition, as far as it holds at every step: the root is at 0, and every other node reached points at
// a neighbour reached at a smaller distance, so mom pointers lead to the root. A distance sent is never below the
// sender's own.
Theorem Tree {
    invariant msg_bound: forall (e: eDist) :: sent e ==> !(e.from is Start) && e.from.reached && e.from.dist <= e.d;
    invariant root_zero: forall (n: Node) :: !(n is Start) && n.reached && n == root() ==> n.dist == 0 && n.mom == n;
    invariant root_first: forall (n: Node, r: Node) :: !(n is Start) && n.reached && r == root() ==>
        !(r is Start) && r.reached;
    invariant mom_closer: forall (n: Node) :: !(n is Start) && n.reached && n != root() ==>
        n.mom in nbrs(n) && !(n.mom is Start) && n.mom.reached && n.mom.dist < n.dist;
}

// SpanTree.cfg: INVARIANT TypeOK, PROPERTIES Liveness Safety, for 5 nodes. TypeOK and Tree are proved for any graph;
// Liveness (no step is enabled in the end) and Safety (the tree then: every node reachable at its distance, with a mom
// one closer) are PTst's Converges.
Proof SpanTree_cfg {
    prove graph;
    prove TypeOK using graph;
    prove Tree using graph, TypeOK;
}
// APSpanTree.cfg: a 3-node line, INVARIANT TypeOK, which Apalache checks to a bounded depth
Proof APSpanTree_cfg {
    prove graph;
    prove TypeOK using graph;
}
// SpanTreeRandom.cfg: 6 nodes, edges chosen at random, INVARIANT TypeOK, PROPERTIES Liveness Safety
Proof SpanTreeRandom_cfg {
    prove graph;
    prove TypeOK using graph;
    prove Tree using graph, TypeOK;
}
// SpanTreeTest4Nodes.cfg and SpanTreeTest5Nodes.cfg: every graph of 4 and of 5 nodes, INVARIANT TypeOK, PROPERTIES
// Liveness Safety. Upstream has no TLC result for 5 nodes (about 25 minutes); here it holds for any graph.
Proof SpanTreeTest4Nodes_cfg {
    prove graph;
    prove TypeOK using graph;
    prove Tree using graph, TypeOK;
}
Proof SpanTreeTest5Nodes_cfg {
    prove graph;
    prove TypeOK using graph;
    prove Tree using graph, TypeOK;
}
// SpanTree_proof.tla: THEOREM TypeCorrect == Spec => []TypeOK
Proof SpanTree_proof {
    prove graph;
    prove TypeOK using graph;
}
