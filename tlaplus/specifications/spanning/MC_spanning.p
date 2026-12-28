// MC_spanning.tla as P: spanning.p on MC_spanning's graph, processes 1, 2 and 3 with only the edges <<1, 2>> and
// <<1, 3>>, root 1. Process 2 takes 1 as its parent, which isn't its neighbour, so TypeOK fails, as upstream.
// verify: machines=3 depth=6

event eMsg: (from: Proc);
event eReport;
event eParent: (i: Proc, prnt: Proc);

pure root(): Proc;
pure nbrs(i: Proc): set[Proc];
pure id(i: Proc): int;
init-condition root() is Proc && id(root()) == 1;
init-condition forall (i: Proc, k: Proc) :: 1 <= id(i) && id(i) <= 3 && (id(i) == id(k) ==> i == k);
init-condition forall (i: Proc, k: Proc) :: (k in nbrs(i)) == (id(i) == 1 && id(k) != 1);
init-condition forall (i: Proc) :: !(default(Proc) in nbrs(i));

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

// MC_spanning.cfg: INVARIANTS TypeOK and SntMsg; TypeOK fails
Proof MC_spanning_cfg {
    prove graph;
    prove routing using graph;
    prove SntMsg using graph, routing;
    prove TypeOK using graph, routing, SntMsg;
}
