// Echo.tla (Chang's echo algorithm) as P: a Node machine per node of a connected, undirected graph. The initiator
// sends an explorer eM to each neighbour. A node's first message is an eM, whose sender becomes its parent, and it
// forwards eM to its other neighbours. Once a node has a message from every neighbour it is done, and a node but the
// initiator echoes eC to its parent. Every eC a node gets makes its sender a child. Nodes announce eDone for PTst.

event eM: (sndr: Node);
event eC: (sndr: Node);
event eDone: (n: Node, parent: Node, children: set[Node]);

// The graph: nbrs(n) are n's neighbours, the relation R irreflexive and symmetric; it is connected in PTst's worlds
pure initiator(): Node;
pure nbrs(n: Node): set[Node];
init-condition initiator() is Node;
init-condition forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m)) && !(n in nbrs(n));
init-condition forall (n: Node) :: !(default(Node) in nbrs(n));

machine Node {
    var parent: Node;
    var children: set[Node];
    var rcvd: int;

    start state Start {
        entry {
            var q: Node;
            parent = default(Node);
            children = default(set[Node]);
            rcvd = 0;
            if (this == initiator()) {
                foreach (q in nbrs(this)) {
                    send q, eM, (sndr = this,);
                }
                if (sizeof(nbrs(this)) == 0) {
                    Finish();
                }
            }
            goto Echoing;
        }
    }
    state Echoing {
        on eM do (m: (sndr: Node)) {
            var q: Node;
            rcvd = rcvd + 1;
            if (this != initiator() && rcvd == 1) {
                parent = m.sndr;
                foreach (q in nbrs(this))
                    invariant forall new (e: event) :: e is eM;
                    invariant forall new (e: eM) :: e.sndr == this;
                    invariant forall new (e: eM) :: forall (n: machine) :: e targets n ==> n is Node;
                    invariant forall new (e: eM) :: forall (n: Node) :: e targets n ==> n in nbrs(this);
                {
                    if (q != m.sndr) {
                        send q, eM, (sndr = this,);
                    }
                }
            }
            Finish();
        }
        on eC do (m: (sndr: Node)) {
            rcvd = rcvd + 1;
            assert this == initiator() || rcvd > 1, "the first message is an echo";
            children += (m.sndr);
            Finish();
        }
    }
    state Done {
    }

    // done once every neighbour has been heard from: echo to the parent
    fun Finish() {
        if (rcvd < sizeof(nbrs(this))) {
            return;
        }
        announce eDone, (n = this, parent = parent, children = children);
        if (this != initiator()) {
            send parent, eC, (sndr = this,);
        }
        goto Done;
    }
}

Lemma graph {
    invariant initiator_node: initiator() is Node;
    invariant symmetric: forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m)) && !(n in nbrs(n));
    invariant no_null: forall (n: Node) :: !(default(Node) in nbrs(n));
}
// TypeOK (but for rcvd <= Cardinality(nbrs)), InitiatorNoParent, ParentIsNeighbor, and ParentChild's first half: a
// node's children have it as their parent
Theorem TypeOK {
    invariant m_to: forall (e: eM, m: machine) :: sent e && e targets m ==> m is Node;
    invariant c_to: forall (e: eC, m: machine) :: sent e && e targets m ==> m is Node;
    invariant m_from: forall (e: eM, n: Node) :: sent e && e targets n ==> e.sndr in nbrs(n);
    invariant m_heard: forall (e: eM) :: sent e ==> e.sndr == initiator() || (!(e.sndr is Start) && e.sndr.rcvd >= 1);
    invariant c_from: forall (e: eC, n: Node, s: Node) :: sent e && e targets n && e.sndr == s ==>
        s in nbrs(n) && !(s is Start) && s.parent == n;
    invariant initiator_no_parent: forall (n: Node) :: !(n is Start) && n == initiator() ==> n.parent == default(Node);
    invariant parent_is_neighbor: forall (n: Node) :: !(n is Start) && n.parent != default(Node) ==>
        n.parent in nbrs(n);
    invariant rcvd_nat: forall (n: Node) :: !(n is Start) ==> n.rcvd >= 0;
    invariant parent_fixed: forall (n: Node) :: !(n is Start) && n != initiator() ==>
        (n.rcvd == 0) == (n.parent == default(Node));
    // so a parent's eM came first, and an eC never does
    invariant parent_heard: forall (n: Node, p: Node) :: !(n is Start) && n.parent == p && p != default(Node) ==>
        p == initiator() || (!(p is Start) && p.rcvd >= 1);
    invariant parent_child: forall (m: Node, n: Node) :: !(m is Start) && n in m.children ==>
        !(n is Start) && n.parent == m;
    invariant c_after_m: forall (e: eC, n: Node) :: sent e && e targets n ==> n == initiator() ||
        (!(n is Start) && n.rcvd >= 1);
}

// MCEcho.cfg: INVARIANTS TypeOK and AncestorProperties, for three nodes all neighbours. AncestorProperties (once all
// are done, the parent links lead every node to the initiator, without a cycle) needs the transitive closure and
// rcvd <= Cardinality(nbrs) a count, so neither is first-order; PTst's spec checks both, with Termination.
Proof MCEcho_cfg {
    prove graph, TypeOK;
}
