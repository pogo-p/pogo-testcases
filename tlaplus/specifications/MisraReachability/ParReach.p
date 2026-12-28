// ParReach.tla as P: a Proc machine per process and a Store machine serving the shared marked and vroot. Each PCal
// step on them is a request: a picks a node of vroot (ePick, answered eGot or eEmpty), b marks it or, if marked
// already, drops it from vroot (eMark, answered eMarked), and c adds the successors to vroot one at a time (eAdd,
// answered eAdded). Nodes are 0..nodes()-1 and Succ is edge(m, n). A process walks c over the nodes one a step,
// with an eNext it sends itself; toVroot is the successors it has not reached yet. Reachable is reach(n), the nodes
// with a path from the root (init conditions, closed under edges and each reached at a shorter distance).

event ePick: (p: Proc);
event eGot: (v: int);
event eEmpty;
event eMark: (p: Proc, u: int);
event eMarked: (u: int, fresh: bool);
event eNext;
event eAdd: (p: Proc, w: int);
event eAdded;

pure nodes(): int;
pure root(): int;
pure edge(m: int, n: int): bool;
pure reach(n: int): bool;
pure graph(): Store;
pure node(n: int): bool = 0 <= n && n < nodes();
init-condition node(root()) && reach(root());
init-condition forall (m: int, n: int) :: edge(m, n) ==> node(m) && node(n);
init-condition forall (m: int, n: int) :: reach(m) && edge(m, n) ==> reach(n);
init-condition graph() is Store && forall (s: Store) :: s == graph();
init-condition exists (p: Proc) :: p is Proc; // Procs # {}

machine Store {
    var marked: set[int];
    var vroot: set[int];
    start state Start {
        defer ePick;
        entry {
            marked = default(set[int]);
            vroot = default(set[int]);
            vroot += (root());
            goto Serving;
        }
    }
    state Serving {
        on ePick do (m: (p: Proc)) { // a: with (v \in vroot)
            if (sizeof(vroot) > 0) {
                send m.p, eGot, (v = choose(vroot),);
            } else {
                send m.p, eEmpty;
            }
        }
        on eMark do (m: (p: Proc, u: int)) { // b
            if (m.u in marked) {
                vroot -= (m.u);
                send m.p, eMarked, (u = m.u, fresh = false);
            } else {
                marked += (m.u);
                send m.p, eMarked, (u = m.u, fresh = true);
            }
        }
        on eAdd do (m: (p: Proc, w: int)) { // c
            vroot += (m.w);
            send m.p, eAdded;
        }
    }
}

machine Proc {
    var u: int;
    var w: int; // c's next node
    start state Start {
        entry {
            send graph(), ePick, (p = this,);
            goto Picking;
        }
    }
    state Picking {
        on eGot do (m: (v: int)) {
            u = m.v;
            send graph(), eMark, (p = this, u = u);
            goto Marking;
        }
        on eEmpty goto Done;
    }
    state Marking {
        on eMarked do (m: (u: int, fresh: bool)) {
            if (m.fresh) {
                w = 0;
                send this, eNext;
                goto Scanning;
            }
            send graph(), ePick, (p = this,);
            goto Picking;
        }
    }
    state Scanning {
        on eNext do {
            if (w >= nodes()) {
                send graph(), ePick, (p = this,);
                goto Picking;
            }
            if (edge(u, w)) {
                send graph(), eAdd, (p = this, w = w);
                goto Adding;
            }
            w = w + 1;
            send this, eNext;
        }
    }
    state Adding {
        on eAdded do {
            w = w + 1;
            send this, eNext;
            goto Scanning;
        }
    }
    state Done {}
}

// toVroot[p]: u's successors p has still to add, all of them while its fresh eMarked is on its way
pure toVroot(p: Proc, n: int): bool = edge(p.u, n) && ((p is Scanning && n >= p.w) || (p is Adding && n > p.w) ||
    (p is Marking && exists (e: eMarked) :: inflight e && e targets p && e.fresh));
// marked and vroot, {} and {Root} until the store starts
pure isMarked(s: Store, n: int): bool = !(s is Start) && n in s.marked;
pure inVroot(s: Store, n: int): bool = (s is Start && n == root()) || (!(s is Start) && n in s.vroot);
// vrootBar: vroot, every toVroot, and the nodes being added
pure vrootBar(s: Store, n: int): bool = inVroot(s, n) || (exists (p: Proc) :: toVroot(p, n)) ||
    exists (e: eAdd) :: inflight e && e.w == n;

Lemma setup {
    invariant root_node: node(root()) && reach(root());
    invariant edges: forall (m: int, n: int) :: edge(m, n) ==> node(m) && node(n);
    invariant closed: forall (m: int, n: int) :: reach(m) && edge(m, n) ==> reach(n);
    invariant one_store: graph() is Store && forall (s: Store) :: s == graph();
    invariant some_proc: exists (p: Proc) :: p is Proc;
}
// Each process has one request or answer on its way, or its own eNext, as its state says
Lemma routing {
    invariant pick_to: forall (e: ePick, m: machine) :: sent e && e targets m ==> m is Store;
    invariant mark_to: forall (e: eMark, m: machine) :: sent e && e targets m ==> m is Store;
    invariant add_to: forall (e: eAdd, m: machine) :: sent e && e targets m ==> m is Store;
    invariant store_nodes: forall (n: int, s: Store) :: inVroot(s, n) || isMarked(s, n) ==> node(n);
    // till the store starts, the processes wait for their first pick
    invariant starting: forall (s: Store, p: Proc) :: s is Start ==> (p is Start || p is Picking) &&
        !(exists (e: eGot) :: inflight e) && !(exists (e: eEmpty) :: inflight e);
    invariant senders: (forall (e: ePick) :: sent e ==> e.p is Proc) && (forall (e: eMark) :: sent e ==> e.p is Proc) &&
        (forall (e: eAdd) :: sent e ==> e.p is Proc);
    invariant picking: forall (p: Proc) :: p is Picking ==> (exists (e: ePick) :: inflight e && e.p == p) ||
        (exists (e: eGot) :: inflight e && e targets p) || (exists (e: eEmpty) :: inflight e && e targets p);
    invariant pick_from: forall (e: ePick) :: inflight e ==> e.p is Picking &&
        !(exists (g: eGot) :: inflight g && g targets e.p) && !(exists (g: eEmpty) :: inflight g && g targets e.p);
    invariant pick_one: forall (e: ePick, g: ePick) :: inflight e && inflight g && e.p == g.p ==> e == g;
    invariant got_to: forall (e: eGot, p: machine, s: Store) :: inflight e && e targets p ==> p is Picking &&
        node(e.v) && (inVroot(s, e.v) || isMarked(s, e.v)) && !(exists (g: eEmpty) :: inflight g && g targets p);
    invariant got_one: forall (e: eGot, g: eGot, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant empty_to: forall (e: eEmpty, p: machine) :: inflight e && e targets p ==> p is Picking;
    invariant empty_one: forall (e: eEmpty, g: eEmpty, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant marking: forall (p: Proc) :: p is Marking ==> (exists (e: eMark) :: inflight e && e.p == p) ||
        (exists (e: eMarked) :: inflight e && e targets p);
    invariant mark_from: forall (e: eMark, p: Proc) :: inflight e && e.p == p ==> p is Marking && e.u == p.u &&
        node(e.u) &&
        !(exists (g: eMarked) :: inflight g && g targets p);
    invariant mark_one: forall (e: eMark, g: eMark) :: inflight e && inflight g && e.p == g.p ==> e == g;
    invariant marked_to: forall (e: eMarked, p: Proc, s: Store) :: inflight e && e targets p ==> p is Marking &&
        e.u == p.u && (e.fresh ==> isMarked(s, e.u));
    invariant marked_one: forall (e: eMarked, g: eMarked, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant next_to: forall (e: eNext, p: machine) :: inflight e && e targets p ==> p is Scanning;
    invariant scanning: forall (p: Proc) :: p is Scanning ==> exists (e: eNext) :: inflight e && e targets p;
    invariant next_one: forall (e: eNext, g: eNext, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant adding: forall (p: Proc) :: p is Adding ==> (exists (e: eAdd) :: inflight e && e.p == p) ||
        (exists (e: eAdded) :: inflight e && e targets p);
    invariant add_from: forall (e: eAdd, p: Proc) :: inflight e && e.p == p ==> p is Adding && e.w == p.w &&
        edge(p.u, e.w) && !(exists (g: eAdded) :: inflight g && g targets p);
    invariant add_one: forall (e: eAdd, g: eAdd) :: inflight e && inflight g && e.p == g.p ==> e == g;
    invariant added_to: forall (e: eAdded, p: machine) :: inflight e && e targets p ==> p is Adding;
    invariant added_one: forall (e: eAdded, g: eAdded, p: machine) :: inflight e && inflight g && e targets p &&
        g targets p ==> e == g;
    invariant walking: forall (p: Proc, s: Store) :: p is Scanning || p is Adding ==> isMarked(s, p.u) &&
        p.w >= 0 && (p is Adding ==> p.w < nodes() && edge(p.u, p.w));
}
// Inv: toVroot is empty but at c (toVroot above), and a process at b has its u in vroot or marked
Theorem Inv {
    invariant at_b: forall (p: Proc, s: Store) :: p is Marking ==> node(p.u) &&
        (inVroot(s, p.u) || isMarked(s, p.u));
}
// Misra's invariants of marked and vrootBar: R!Inv1, and every node in them is reachable
Theorem Misra {
    invariant root_in: forall (s: Store) :: isMarked(s, root()) || vrootBar(s, root());
    invariant succ_in: forall (n: int, m: int, s: Store) :: isMarked(s, n) && edge(n, m) ==>
        isMarked(s, m) || vrootBar(s, m);
    invariant reachable: forall (n: int, s: Store) :: isMarked(s, n) || vrootBar(s, n) ==> reach(n);
}
// Once all processes are done, vroot is empty: some process is at work while it is not
Lemma working {
    invariant busy: forall (n: int, s: Store) :: inVroot(s, n) ==> exists (p: Proc) :: !(p is Done) &&
        !(exists (e: eEmpty) :: inflight e && e targets p);
}
// PartialCorrectness: done, marked holds the root, is closed under edges and holds only reachable nodes, so it is
// Reachable, the least such set
Theorem PartialCorrectness {
    invariant done: forall (s: Store) :: (forall (p: Proc) :: p is Done) ==> isMarked(s, root()) &&
        (forall (n: int, m: int) :: isMarked(s, n) && edge(n, m) ==> isMarked(s, m)) &&
        (forall (n: int) :: isMarked(s, n) ==> reach(n));
}

// MCParReach.cfg: INVARIANT Inv, for 4 nodes and 2 processes; here any graph and number. PROPERTY Refines (ParReach
// implements Misra's algorithm, under marked and vrootBar) is proved for what it carries over: Misra's invariants and
// PartialCorrectness. Termination is PTst's spec.
Proof MCParReach_cfg {
    prove setup, routing;
    prove Inv using setup, routing;
    prove Misra using setup, routing, Inv;
    prove working using setup, routing;
    prove PartialCorrectness using setup, routing, Misra, working;
}

// APParReach.cfg: INVARIANT Inv, for Apalache
Proof APParReach_cfg {
    prove setup, routing;
    prove Inv using setup, routing;
}

// ParReachProofs.tla: the refinement, as MCParReach_cfg above
Proof ParReachProofs_proof {
    prove setup, routing;
    prove Inv using setup, routing;
    prove Misra using setup, routing, Inv;
    prove working using setup, routing;
    prove PartialCorrectness using setup, routing, Misra, working;
}

// MCReachable.cfg and ReachableProofs.tla: Reachable.p; MCReachabilityTest*.cfg: ReachabilityTest.p
// ReachabilityProofs.tla: not translated: its lemmas, Reachable0-3 from paths, are ReachabilityTest.p's Test,
// proved there; Reachable.p assumes them, as ReachableProofs does
