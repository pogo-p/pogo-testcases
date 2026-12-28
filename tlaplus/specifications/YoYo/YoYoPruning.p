// YoYoPruning.tla (Yo-Yo leader election with pruning) as P: YoYoNoPruning.p, plus pruning in the up phase. Of the
// incoming edges that sent the same value a node keeps one, picked at random, and asks the others to prune theirs
// (the prune flag of its eUp); a sink with one incoming edge prunes that too and goes inactive. A pruned edge leaves
// both ends. The node left with no edges, the smallest, is the leader. As in YoYoNoPruning.p, a node goes over its
// edges one a step and turns or drops an outgoing edge as its reply comes; the edge kept for a value is the first
// replied to. Nodes announce when they go inactive or lead.

event eDown: (sndr: Node, val: int);
event eUp: (sndr: Node, yes: bool, prune: bool);
event eStep; // the next edge of a phase done one edge a step
event eInactive: (n: Node);
event eLeader: (n: Node);

pure id(n: Node): int;
pure nbrs(n: Node): set[Node];
init-condition forall (n: Node, m: Node) :: (id(n) == id(m)) == (n == m);
init-condition forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m)) && !(n in nbrs(n));
init-condition forall (n: Node) :: !(default(Node) in nbrs(n));

machine Node {
    var incoming: set[Node];
    var outgoing: set[Node];
    var todo: set[Node];       // the edges this phase has still to go over
    var missing: set[Node];    // incoming edges whose value hasn't come this round
    var downs: map[Node, int]; // the values that came, by incoming edge
    var min: int;              // the smallest of them; a source's own id
    var pending: set[Node];    // outgoing edges whose reply hasn't come
    var noes: set[Node];       // outgoing edges that said no and aren't pruned: incoming from the next round
    var anyNo: bool;           // an outgoing edge said no
    var sink: bool;            // no outgoing edge this round
    var lone: bool;            // a sink with one incoming edge (isLoneSink)
    var keep: map[int, Node];  // the incoming edge kept for each value
    var source: bool;

    start state Start {
        entry {
            incoming = default(set[Node]);
            outgoing = default(set[Node]);
            todo = nbrs(this);
            missing = default(set[Node]);
            downs = default(map[Node, int]);
            min = 0;
            pending = default(set[Node]);
            noes = default(set[Node]);
            anyNo = false;
            sink = false;
            lone = false;
            keep = default(map[int, Node]);
            source = true;
            send this, eStep;
            goto Init;
        }
    }
    state Init { // each edge from the smaller id
        defer eDown;
        on eStep do {
            var m: Node;
            if (todo == default(set[Node])) {
                Round();
            } else {
                m = choose(todo);
                todo -= (m);
                if (id(m) < id(this)) {
                    incoming += (m);
                } else {
                    outgoing += (m);
                }
                send this, eStep;
            }
        }
    }
    state Down {
        on eStep do { // DownSource
            Send();
        }
        on eDown do (m: (sndr: Node, val: int)) { // DownOther
            assert m.sndr in missing, "a down not along an incoming edge, or a second one";
            missing -= (m.sndr);
            if (downs == default(map[Node, int]) || m.val < min) {
                min = m.val;
            }
            downs[m.sndr] = m.val;
            if (missing == default(set[Node])) {
                Send();
            }
        }
    }
    state Sending { // the value down each outgoing edge
        defer eDown, eUp;
        on eStep do {
            var m: Node;
            if (todo == default(set[Node])) {
                if (sink) {
                    Turn();
                } else {
                    goto Up;
                }
            } else {
                m = choose(todo);
                todo -= (m);
                send m, eDown, (sndr = this, val = min);
                send this, eStep;
            }
        }
    }
    state Up {
        defer eDown;
        on eUp do (m: (sndr: Node, yes: bool, prune: bool)) {
            pending -= (m.sndr);
            if (!m.yes) {
                anyNo = true;
                if (!m.prune) {
                    noes += (m.sndr);
                }
            }
            if (!m.yes || m.prune) {
                outgoing -= (m.sndr);
            }
            if (pending == default(set[Node])) {
                Turn();
            }
        }
    }
    state Replying { // UpOther: a reply up each incoming edge
        defer eDown;
        on eStep do {
            var m: Node;
            var v: int;
            var kept: bool;
            var yes: bool;
            if (todo == default(set[Node])) {
                if (lone) {
                    announce eInactive, (n = this,);
                    goto Inactive;
                }
                Round();
            } else {
                m = choose(todo);
                todo -= (m);
                v = downs[m];
                kept = !(v in keep);
                if (kept) {
                    keep[v] = m;
                }
                yes = !anyNo && v == min;
                if (kept && !lone) {
                    if (yes) {
                        incoming += (m);
                    } else {
                        outgoing += (m);
                    }
                }
                send m, eUp, (sndr = this, yes = yes, prune = !kept || lone);
                send this, eStep;
            }
        }
    }
    state Leader {
    }
    state Inactive {
    }

    // A round's down phase: a source sends its id next step, another node waits for its incoming edges' values; a
    // node with no edges left leads
    fun Round() {
        if (incoming == default(set[Node]) && outgoing == default(set[Node])) {
            announce eLeader, (n = this,);
            goto Leader;
        } else {
            source = incoming == default(set[Node]);
            missing = incoming;
            downs = default(map[Node, int]);
            if (source) {
                min = id(this);
                send this, eStep;
            }
            goto Down;
        }
    }
    fun Send() {
        todo = outgoing;
        pending = outgoing;
        sink = outgoing == default(set[Node]);
        anyNo = false;
        send this, eStep;
        goto Sending;
    }
    // UpSource takes the edges that said no and weren't pruned as incoming; UpOther also replies
    fun Turn() {
        if (incoming == default(set[Node])) {
            incoming = noes;
            noes = default(set[Node]);
            Round();
        } else {
            lone = sink && sizeof(incoming) == 1;
            todo = incoming;
            incoming = noes;
            noes = default(set[Node]);
            keep = default(map[int, Node]);
            send this, eStep;
            goto Replying;
        }
    }
}

Lemma graph {
    invariant unique: forall (n: Node, m: Node) :: (id(n) == id(m)) == (n == m);
    invariant symmetric: forall (n: Node, m: Node) :: (m in nbrs(n)) == (n in nbrs(m)) && !(n in nbrs(n));
    invariant no_null: forall (n: Node) :: !(default(Node) in nbrs(n));
}
Lemma routing {
    invariant down_to: forall (e: eDown, m: machine) :: sent e && e targets m ==> m is Node;
    invariant up_to: forall (e: eUp, m: machine) :: sent e && e targets m ==> m is Node;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Node;
    invariant step_self: forall (e: eStep, n: Node) :: inflight e && e targets n ==>
        n is Init || n is Sending || n is Replying || (n is Down && n.source);
    invariant step_one: forall (e: eStep, f: eStep, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
}
// A node's edges: each neighbour's is incoming, outgoing or neither (pruned), but not yet oriented (Init), being
// replied to (Replying), or said no and incoming next round (Up); a leader or an inactive node has none
Lemma edges {
    invariant within: forall (n: Node, m: Node) :: !(n is Start) ==> (m in n.incoming ==> m in nbrs(n)) &&
        (m in n.outgoing ==> m in nbrs(n)) && (m in n.todo ==> m in nbrs(n)) && (m in n.noes ==> m in nbrs(n)) &&
        !(m in n.incoming && m in n.outgoing);
    invariant init_edges: forall (n: Node, m: Node) :: n is Init ==> (m in nbrs(n) ==> m in n.todo ||
        m in n.incoming || m in n.outgoing) && (m in n.todo ==> !(m in n.incoming) && !(m in n.outgoing)) &&
        (m in n.incoming ==> id(m) < id(n)) && (m in n.outgoing ==> id(n) < id(m));
    invariant up_edges: forall (n: Node, m: Node) :: n is Up && m in n.noes ==> !(m in n.incoming) &&
        !(m in n.outgoing);
    invariant reply_edges: forall (n: Node, m: Node) :: n is Replying && m in n.todo ==> !(m in n.incoming) &&
        !(m in n.outgoing);
    invariant noes_up: forall (n: Node, m: Node) :: !(n is Start) && m in n.noes ==> n is Up;
    invariant ended: forall (n: Node) :: (n is Leader || n is Inactive) ==> n.incoming == default(set[Node]) &&
        n.outgoing == default(set[Node]);
    invariant nodes_only: forall (n: Node) :: !(n is Start) ==> !(default(Node) in n.incoming) &&
        !(default(Node) in n.outgoing) && !(default(Node) in n.todo) && !(default(Node) in n.noes) &&
        !(default(Node) in n.missing) && !(default(Node) in n.pending) && !(default(Node) in n.downs);
}
// A round's bookkeeping: what came down, what is still to send, what is still to hear
Lemma rounds {
    invariant down_values: forall (n: Node, m: Node) :: n is Down ==> (m in n.missing ==> m in n.incoming) &&
        (m in n.downs ==> m in n.incoming && !(m in n.missing)) &&
        (m in n.incoming ==> m in n.missing || m in n.downs);
    invariant values_in: forall (n: Node, m: Node) :: (n is Sending || n is Up) ==>
        (m in n.incoming == m in n.downs);
    invariant reply_values: forall (n: Node, m: Node) :: n is Replying && m in n.todo ==> m in n.downs;
    invariant sending: forall (n: Node, m: Node) :: n is Sending ==> (m in n.todo ==> m in n.outgoing) &&
        (m in n.pending == m in n.outgoing) && !(m in n.noes);
    invariant waiting: forall (n: Node, m: Node) :: n is Up && m in n.pending ==> m in n.outgoing;
    invariant answered: forall (n: Node) :: (n is Init || n is Down || n is Replying || n is Leader ||
        n is Inactive) ==> n.pending == default(set[Node]);
    invariant kind: forall (n: Node) :: (n is Down || n is Sending || n is Up) ==>
        n.source == (n.incoming == default(set[Node]));
    invariant kind_init: forall (n: Node) :: n is Init ==> n.noes == default(set[Node]);
    invariant source_round: forall (n: Node) :: n is Down && n.source ==> n.missing == default(set[Node]) &&
        n.downs == default(map[Node, int]);
    invariant noes_down: forall (n: Node) :: (n is Down || n is Sending || n is Replying) ==>
        n.noes == default(set[Node]);
    invariant sinks: forall (n: Node) :: (n is Sending ==> n.pending == n.outgoing &&
        n.sink == (n.outgoing == default(set[Node]))) &&
        (n is Up ==> !n.sink);
    invariant lone_sink: forall (n: Node) :: n is Replying && n.lone ==> n.incoming == default(set[Node]) &&
        n.outgoing == default(set[Node]);
}
// NeighborInv: the two ends of an edge agree on its direction, but while a no or a prune is on its way, or one end
// hasn't oriented it yet, or the head has the tail's value and hasn't replied
Theorem NeighborInv {
    invariant tail: forall (a: Node, b: Node) :: !(a is Start) && b in a.outgoing ==>
        (!(b is Start) && a in b.incoming) || ((b is Start || (b is Init && a in b.todo)) && id(a) < id(b)) ||
        (b is Replying && a in b.todo) || (b is Up && a in b.noes) ||
        (!(b is Start) && b in a.pending && (a is Up || (a is Sending && !(b in a.todo))) && !(a in b.incoming) &&
            !(b is Init) && !(b is Replying && a in b.todo) && !(b is Up && a in b.noes)) ||
        (!(b is Start) && a in b.outgoing && a in b.pending && (b is Up || (b is Sending && !(a in b.todo))));
    invariant head: forall (a: Node, b: Node) :: !(a is Start) && b in a.incoming ==>
        (!(b is Start) && a in b.outgoing) || ((b is Start || (b is Init && a in b.todo)) && id(b) < id(a));
    invariant unoriented: forall (a: Node, b: Node) :: (a is Start || (a is Init && b in a.todo)) &&
        b in nbrs(a) ==> (id(b) < id(a) ==> (!(b is Start) && a in b.outgoing) || b is Start ||
        (b is Init && a in b.todo)) && (id(a) < id(b) ==> (!(b is Start) && a in b.incoming) || b is Start ||
        (b is Init && a in b.todo));
    invariant replying: forall (a: Node, b: Node) :: a is Replying && b in a.todo ==> a in b.outgoing &&
        a in b.pending && (b is Up || (b is Sending && !(a in b.todo)));
    invariant turned: forall (a: Node, b: Node) :: a is Up && b in a.noes ==> !(b is Start) && a in b.outgoing;
    invariant got: forall (n: Node, s: Node) :: (n is Down || n is Sending || n is Up) && s in n.downs ==>
        n in s.outgoing && n in s.pending && (s is Up || (s is Sending && !(n in s.todo)));
}
// TypeOK: edges are the graph's; a down goes down an outgoing edge, a reply up one, one each a round
Theorem TypeOK {
    invariant down_msg: forall (e: eDown, n: Node) :: inflight e && e targets n ==> !(e.sndr is Start) &&
        n in e.sndr.outgoing && n in e.sndr.pending && (e.sndr is Up || (e.sndr is Sending && !(n in e.sndr.todo))) &&
        (n is Start || (n is Init && (e.sndr in n.todo || e.sndr in n.incoming)) ||
        (n is Down && e.sndr in n.missing) || (n is Replying && e.sndr in n.incoming && !(e.sndr in n.todo)) ||
        (n is Up && e.sndr in n.noes) || ((n is Up || (n is Sending && !(e.sndr in n.todo))) &&
        e.sndr in n.outgoing && e.sndr in n.pending));
    invariant down_one: forall (e: eDown, f: eDown, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n && e.sndr == f.sndr ==> e == f;
    invariant up_tail: forall (e: eUp, t: Node) :: inflight e && e targets t ==> !(t is Start) &&
        !(e.sndr is Start) && e.sndr in t.outgoing && e.sndr in t.pending &&
        (t is Up || (t is Sending && !(e.sndr in t.todo)));
    invariant up_head: forall (e: eUp, t: Node) :: inflight e && e targets t ==>
        ((e.sndr is Down || e.sndr is Sending || e.sndr is Up) ==> !(t in e.sndr.downs)) &&
        (e.sndr is Replying ==> !(t in e.sndr.todo)) && !(e.sndr is Init) && !(t in e.sndr.noes);
    invariant up_pruned: forall (e: eUp, t: Node) :: inflight e && e targets t && e.prune ==>
        !(t in e.sndr.incoming) && !(t in e.sndr.outgoing) && !(t in e.sndr.pending);
    invariant up_yes: forall (e: eUp, t: Node) :: inflight e && e targets t && !e.prune && e.yes ==>
        t in e.sndr.incoming && (e.sndr is Down ==> t in e.sndr.missing) && !(e.sndr is Sending || e.sndr is Up);
    invariant up_no: forall (e: eUp, t: Node) :: inflight e && e targets t && !e.prune && !e.yes ==>
        t in e.sndr.outgoing && ((e.sndr is Sending || e.sndr is Up) ==> t in e.sndr.pending);
    invariant up_after: forall (e: eUp, d: eDown, t: Node) :: inflight e && inflight d && e targets t &&
        d targets e.sndr ==> d.sndr != t;
    invariant up_alone: forall (e: eUp, f: eUp, t: Node) :: inflight e && inflight f && e targets t &&
        f targets e.sndr ==> f.sndr != t;
    invariant up_one: forall (e: eUp, f: eUp, t: Node) :: inflight e && inflight f && e targets t &&
        f targets t && e.sndr == f.sndr ==> e == f;
    invariant down_from: forall (e: eDown, n: Node) :: sent e && e targets n ==> e.sndr in nbrs(n);
    invariant up_from: forall (e: eUp, n: Node) :: sent e && e targets n ==> e.sndr in nbrs(n);
}

// MCYoYoPruning.cfg: INVARIANTS TypeOK, NeighborInv and FinishIffTerminated, PROPERTY Liveness, for five nodes; the
// proof is for any graph. Not proved: FinishIffTerminated (~ENABLED Next <=> Termination) and Liveness
// (<>Termination), which say that the run ends, and only with node 1 leading; PTst checks both.
Proof MCYoYoPruning_cfg {
    prove graph, routing, edges, rounds, NeighborInv, TypeOK;
}
// YoYoAllGraphs.cfg: the same, over every connected graph of five nodes; here any graph
Proof YoYoAllGraphs_cfg {
    prove graph, routing, edges, rounds, NeighborInv, TypeOK;
}
