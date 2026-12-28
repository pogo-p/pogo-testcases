// YoYoNoPruning.tla (Yo-Yo leader election, no pruning) as P: a Node machine per node of a connected undirected graph,
// each with a unique id(n). Edges are oriented from the smaller id to the larger, so sources are candidates. Each
// round is two phases. Down: a source sends its id along its outgoing edges; another node waits for a value from every
// incoming edge and sends on the smallest (eDown). Up: a node waits for a reply from every outgoing edge (eUp); a
// source turns the edges that said no; another node, if all said yes, says yes to the incoming edges that sent the
// smallest value and no to the rest, else no to all, and turns each edge it said no along or heard no on. P differs:
// a node goes over its edges one a step (eStep, to itself) where TLA sends to all or orients all at once, keeps the
// smallest value as values come, and turns an outgoing edge as its no comes. A down a node gets before its round is
// the next round's, so it waits. Nodes announce whether they are a source.

event eDown: (sndr: Node, val: int);
event eUp: (sndr: Node, yes: bool);
event eStep; // the next edge of a phase done one edge a step
event eKind: (n: Node, source: bool);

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
    var noes: set[Node];       // outgoing edges that said no: incoming from the next round
    var allYes: bool;          // every outgoing edge said yes
    var source: bool;          // a source, as last announced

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
            allYes = false;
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
                if (pending == default(set[Node])) { // a sink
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
        on eUp do (m: (sndr: Node, yes: bool)) {
            pending -= (m.sndr);
            if (!m.yes) {
                outgoing -= (m.sndr);
                noes += (m.sndr);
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
            var yes: bool;
            if (todo == default(set[Node])) {
                Round();
            } else {
                m = choose(todo);
                todo -= (m);
                yes = allYes && downs[m] == min;
                if (yes) {
                    incoming += (m);
                } else {
                    outgoing += (m);
                }
                send m, eUp, (sndr = this, yes = yes);
                send this, eStep;
            }
        }
    }

    // A round's down phase: a source sends its id next step, another node waits for its incoming edges' values
    fun Round() {
        assert source || incoming != default(set[Node]), "NoNewSource";
        source = incoming == default(set[Node]);
        announce eKind, (n = this, source = source);
        missing = incoming;
        downs = default(map[Node, int]);
        if (source) {
            min = id(this);
            send this, eStep;
        }
        goto Down;
    }
    fun Send() {
        todo = outgoing;
        pending = outgoing;
        send this, eStep;
        goto Sending;
    }
    // UpSource turns the edges that said no; UpOther also replies, yes to the smallest if all said yes, else no
    fun Turn() {
        if (incoming == default(set[Node])) {
            incoming = noes;
            noes = default(set[Node]);
            Round();
        } else {
            allYes = noes == default(set[Node]);
            todo = incoming;
            incoming = noes;
            noes = default(set[Node]);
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
// A node's edges: each neighbour's is incoming or outgoing, else not yet oriented (Init), being replied to
// (Replying), or said no and incoming next round (Up)
Lemma edges {
    invariant within: forall (n: Node, m: Node) :: !(n is Start) ==> (m in n.incoming ==> m in nbrs(n)) &&
        (m in n.outgoing ==> m in nbrs(n)) && (m in n.todo ==> m in nbrs(n)) && (m in n.noes ==> m in nbrs(n)) &&
        !(m in n.incoming && m in n.outgoing);
    invariant init_edges: forall (n: Node, m: Node) :: n is Init ==> (m in nbrs(n) ==> m in n.todo ||
        m in n.incoming || m in n.outgoing) && (m in n.todo ==> !(m in n.incoming) && !(m in n.outgoing)) &&
        (m in n.incoming ==> id(m) < id(n)) && (m in n.outgoing ==> id(n) < id(m));
    invariant round_edges: forall (n: Node, m: Node) :: (n is Down || n is Sending) ==>
        (m in nbrs(n) ==> m in n.incoming || m in n.outgoing);
    invariant up_edges: forall (n: Node, m: Node) :: n is Up ==> (m in nbrs(n) ==> m in n.incoming ||
        m in n.outgoing || m in n.noes) && (m in n.noes ==> !(m in n.incoming) && !(m in n.outgoing));
    invariant reply_edges: forall (n: Node, m: Node) :: n is Replying ==> (m in nbrs(n) ==> m in n.incoming ||
        m in n.outgoing || m in n.todo) && (m in n.todo ==> !(m in n.incoming) && !(m in n.outgoing));
    invariant noes_up: forall (n: Node, m: Node) :: !(n is Start) && m in n.noes ==> n is Up;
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
    invariant kind: forall (n: Node) :: (n is Down || n is Sending || n is Up) ==>
        n.source == (n.incoming == default(set[Node]));
    invariant kind_init: forall (n: Node) :: n is Init ==> n.source && n.noes == default(set[Node]);
    invariant kind_reply: forall (n: Node) :: n is Replying ==> !n.source;
    invariant source_round: forall (n: Node) :: n is Down && n.source ==> n.missing == default(set[Node]) &&
        n.downs == default(map[Node, int]);
    invariant noes_down: forall (n: Node) :: (n is Down || n is Sending || n is Replying) ==>
        n.noes == default(set[Node]);
}
// NeighborInv: the two ends of an edge agree on its direction, but while a no is on its way, or one end hasn't oriented
// it yet, or the head has the tail's value and hasn't replied
Theorem NeighborInv {
    invariant tail: forall (a: Node, b: Node) :: !(a is Start) && b in a.outgoing ==>
        (!(b is Start) && a in b.incoming) || ((b is Start || (b is Init && a in b.todo)) && id(a) < id(b)) ||
        (b is Replying && a in b.todo) || (b is Up && a in b.noes) ||
        (!(b is Start) && a in b.outgoing &&
        ((b in a.pending && (a is Up || (a is Sending && !(b in a.todo)))) ||
        (a in b.pending && (b is Up || (b is Sending && !(a in b.todo))))));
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
    invariant up_msg: forall (e: eUp, t: Node) :: inflight e && e targets t ==> !(t is Start) &&
        !(e.sndr is Start) && e.sndr in t.outgoing && e.sndr in t.pending &&
        (t is Up || (t is Sending && !(e.sndr in t.todo))) &&
        (e.yes ==> t in e.sndr.incoming && (e.sndr is Down ==> t in e.sndr.missing) &&
            !(e.sndr is Sending || e.sndr is Up) && (e.sndr is Replying ==> !(t in e.sndr.todo))) &&
        (!e.yes ==> t in e.sndr.outgoing && (e.sndr is Replying ==> !(t in e.sndr.todo)) &&
            ((e.sndr is Sending || e.sndr is Up) ==> t in e.sndr.pending));
    invariant up_after: forall (e: eUp, d: eDown, t: Node) :: inflight e && inflight d && e targets t &&
        d targets e.sndr ==> d.sndr != t;
    invariant up_alone: forall (e: eUp, f: eUp, t: Node) :: inflight e && inflight f && e targets t &&
        f targets e.sndr ==> f.sndr != t;
    invariant up_one: forall (e: eUp, f: eUp, t: Node) :: inflight e && inflight f && e targets t &&
        f targets t && e.sndr == f.sndr ==> e == f;
    invariant down_from: forall (e: eDown, n: Node) :: sent e && e targets n ==> e.sndr in nbrs(n);
    invariant up_from: forall (e: eUp, n: Node) :: sent e && e targets n ==> e.sndr in nbrs(n);
}
// NoNewSource, in the assert where a node announces its kind: a node that has had an incoming edge keeps one, since
// a node with incoming edges replies yes to one at least or turns an edge that said no
Theorem Sources {
    invariant kept: forall (n: Node) :: n is Replying ==> n.incoming != default(set[Node]) ||
        (n.allYes && exists (m: Node) :: m in n.todo && n.downs[m] == n.min);
    invariant smallest: forall (n: Node) :: (n is Sending || n is Up) && !n.source ==>
        exists (m: Node) :: m in n.incoming && n.downs[m] == n.min;
    invariant smallest_down: forall (n: Node) :: n is Down && n.downs != default(map[Node, int]) ==>
        exists (m: Node) :: m in n.downs && n.downs[m] == n.min;
}

// MCYoYoNoPruning.cfg: INVARIANTS TypeOK and NeighborInv, PROPERTIES NoNewSource and Liveness, for five nodes; the
// proof is for any graph. Not proved: Liveness (<>[] that node 1 is the only source); PTst checks it.
Proof MCYoYoNoPruning_cfg {
    prove graph, routing, edges, rounds, NeighborInv, TypeOK;
    prove Sources using graph, routing, edges, rounds, NeighborInv, TypeOK;
}
