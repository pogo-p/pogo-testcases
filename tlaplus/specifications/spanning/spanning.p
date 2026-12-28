// spanning.tla as P: a Proc machine per process, building a spanning tree from root(). The root, and a process once
// it has a parent, sends eMsg once to each neighbour (an edge <<i, k>> of nbrs is k in nbrs(i)). A process without a
// parent takes the sender of the first eMsg it gets as its parent, and later reports it (rpt); further eMsgs are
// dropped, as TLA's never matter again. Processes announce their parent for PTst. Here the neighbour relation is
// symmetric, as in APspanning; MC_spanning.p is the model where it isn't, which breaks TypeOK.

event eMsg: (from: Proc);
event eReport;
event eParent: (i: Proc, prnt: Proc);

pure root(): Proc;
pure nbrs(i: Proc): set[Proc];
init-condition root() is Proc;
init-condition forall (i: Proc) :: !(default(Proc) in nbrs(i));
init-condition forall (i: Proc, k: Proc) :: (k in nbrs(i)) == (i in nbrs(k));

machine Proc {
    var prnt: Proc; // null for NoPrnt
    var rpt: bool;

    start state Start {
        entry {
            prnt = default(Proc);
            rpt = false;
            if (this == root()) {
                SendAll();
            }
            goto Running;
        }
    }
    state Running {
        on eMsg do (m: (from: Proc)) { // Update
            if (this != root() && prnt == default(Proc)) {
                prnt = m.from;
                announce eParent, (i = this, prnt = prnt);
                SendAll();
                send this, eReport;
            }
        }
        on eReport do { // Parent
            rpt = true;
        }
    }

    // Send, to every neighbour
    fun SendAll() {
        var k: Proc;
        foreach (k in nbrs(this)) {
            send k, eMsg, (from = this,);
        }
    }
}

Lemma graph {
    invariant root_proc: root() is Proc;
    invariant no_null: forall (i: Proc) :: !(default(Proc) in nbrs(i));
    invariant symmetric: forall (i: Proc, k: Proc) :: (k in nbrs(i)) == (i in nbrs(k));
}
Lemma routing {
    invariant msg_to: forall (e: eMsg, m: machine) :: sent e && e targets m ==> m is Proc && e.from is Proc;
    invariant report_to: forall (e: eReport, m: machine) :: sent e && e targets m ==> m is Proc;
}
// TypeOK: a parent is a neighbour; SntMsg: a process but the root sends only once it has a parent, so along an edge
Theorem TypeOK {
    invariant parent_nbr: forall (i: Proc) :: !(i is Start) && i.prnt != default(Proc) ==> i.prnt in nbrs(i);
    invariant root_no_parent: forall (i: Proc) :: !(i is Start) && i == root() ==> i.prnt == default(Proc);
}
Theorem SntMsg {
    invariant sent_means_can_send: forall (e: eMsg, i: Proc, k: Proc) :: sent e && e.from == i && e targets k ==>
        k in nbrs(i) && (i == root() || (!(i is Start) && i.prnt != default(Proc)));
}

// APspanning.cfg: INVARIANT TypeOK, for three processes in a line
Proof APspanning_cfg {
    prove graph;
    prove routing using graph;
    prove TypeOK, SntMsg using graph, routing;
}
// spanning_proof.tla: THEOREM SntMsgInv, by Inv (PrntDomain, SntMsg, SentMeansCanSend)
Proof spanning_proof {
    prove graph;
    prove routing using graph;
    prove TypeOK, SntMsg using graph, routing;
}
