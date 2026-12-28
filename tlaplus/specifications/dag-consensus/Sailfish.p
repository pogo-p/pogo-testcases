// Sailfish.tla as P: a Node machine per correct node (correctNode: round, log), a Byzantine machine per node of F
// (byzantineNode). TLA's vs and es are reliable broadcast: a vertex's maker sends eVertex (vertex, tInfo) to every
// node, itself first; a node adds it to its view once all it reaches is there (else sends it to itself again), so a
// view is a sub-DAG closed under parents. Spec Dag is vs and es as made (eMade).
// A node takes a round in two steps: eAdvance (eAct) checks the guards on its view and works out its vertex, eMake
// enters the round, commits and sends it. P differs: guards read the view (NoLeaderVoteQuorum over the round-r
// vertices it has); a vertex carries its SubDag (reach) and, if a leader's, PreviousLeader and Linearize, worked out
// once by its maker; OrderSet is the order a foreach takes; log is Linearize of top, the leader vertex last committed.
// Any nodes, Byzantine ones, rounds, leaders, GST and quorums with Sailfish's ASSUMEs.
// verify: timeout=120 explore-timeout=120

type tV = (node: machine, round: int);                          // a vertex; Genesis is (null, 0)
// a vertex's parents, their nodes, SubDag's vertices and, for a leader vertex, prev (PreviousLeader), plin (prev's
// Linearize) and lin (its own)
type tInfo = (parents: set[tV], who: set[machine], reach: set[tV], prev: tV, plin: seq[tV], lin: seq[tV]);

event eVertex: (v: tV, info: tInfo);
event eAdvance;                                                 // a node's own: pick a later round
event eAct;                                                     // a Byzantine node's own: pick a vertex to make
// a node's own: make vertex v, carrying info; nv, a leader's NoLeaderVoteQuorum if it needs one; votes, the nodes of
// v's parents whose vertex references the r-2 leader's
event eMake: (v: tV, info: tInfo, nv: set[machine], votes: set[machine]);
event eMade: (v: tV, info: tInfo);                              // told to specs
event eLog: (node: machine, round: int, log: seq[tV]);

pure nodes(): set[machine];                                     // N
pure correct(): set[machine];                                   // N \ F
pure isQuorum(q: set[machine]): bool;
pure isBlocking(b: set[machine]): bool;
pure leader(r: int): machine;
pure maxRound(): int;                                           // R is 1..maxRound()
pure gst(): int;
init-condition forall (m: machine) :: m in nodes() == (m is Node || m is Byzantine);
init-condition forall (m: machine) :: m in correct() == m is Node;
// beyond the ASSUMEs: rounds bounded for the solver, quorums of nodes (N's subsets), no round-0 leader (Genesis's)
init-condition 1 <= maxRound() && maxRound() <= 10000 && 0 <= gst();
init-condition leader(0) == default(machine) && forall (r: int) :: 1 <= r && r <= maxRound() ==> leader(r) in nodes();
init-condition forall (q: set[machine], m: machine) :: isQuorum(q) && m in q ==> m in nodes();
init-condition isQuorum(correct());                             // CorrectNodesFormQuorum
init-condition forall (q: set[machine], s: set[machine]) :: isQuorum(q) && (forall (m: machine) :: m in q ==> m in s) &&
    (forall (m: machine) :: m in s ==> m in nodes()) ==> isQuorum(s);
init-condition forall (q: set[machine], b: set[machine]) :: isQuorum(q) &&
    (forall (m: machine) :: m in b == (m in q && m is Node)) ==> isBlocking(b);
init-condition forall (b: set[machine], q: set[machine]) :: isBlocking(b) && isQuorum(q) ==>
    exists (m: machine) :: m in b && m in q;
// what the last two give: two quorums share a correct node
init-condition forall (q: set[machine], p: set[machine]) :: isQuorum(q) && isQuorum(p) ==>
    exists (c: Node) :: c in q && c in p;
init-condition forall (q: set[machine]) :: isQuorum(q) ==> exists (c: Node) :: c in q;
init-condition !isQuorum(default(set[machine]));

pure leaderV(r: int): tV = (node = leader(r), round = r);      // LeaderVertex: Genesis for 0
pure isLeaderV(v: tV): bool = v.node == leader(v.round);

// SubDag's vertices: v and what its parents reach
fun Reach(view: map[tV, tInfo], v: tV, parents: set[tV]): set[tV] {
    var reach: set[tV];
    var p: tV;
    var x: tV;
    reach += (v);
    foreach (p in parents)
        invariant forall (q: tV) :: q in parents ==> q in view;
        invariant v in reach;
        invariant forall (y: tV) :: y in reach ==> y == v || y in view;
        invariant forall (q: tV, y: tV) :: q in visited && y in view[q].reach ==> y in reach;
        invariant forall (y: tV) :: y in reach ==> y == v || exists (q: tV) :: q in visited && y in view[q].reach;
    {
        foreach (x in view[p].reach)
            invariant forall (y: tV) :: y in old(reach) ==> y in reach;
            invariant forall (y: tV) :: y in reach ==> y == v || y in view;
            invariant forall (y: tV) :: y in visited ==> y in reach;
            invariant forall (y: tV) :: y in reach ==> y in old(reach) || y in view[p].reach;
        {
            reach += (x);
        }
    }
    return reach;
}

// PreviousLeader: the leader vertex v reaches of the highest round below v's; Genesis, round 0's, if none
fun PreviousLeader(v: tV, reach: set[tV]): tV {
    var prev: tV;
    var x: tV;
    foreach (x in reach)
        invariant prev == default(tV) || (prev in reach && isLeaderV(prev) && 0 < prev.round && prev.round < v.round);
        invariant forall (y: tV) :: y in visited && isLeaderV(y) && y.round < v.round ==> y.round <= prev.round;
    {
        if (isLeaderV(x) && prev.round < x.round && x.round < v.round) {
            prev = x;
        }
    }
    return prev;
}

// Linearize(dag, v) for a leader vertex v: plin, its PreviousLeader's, then the rest of what v reaches but that one
// (seen), then v
fun Linearize(v: tV, reach: set[tV], plin: seq[tV], seen: set[tV]): seq[tV] {
    var x: tV;
    var lin: seq[tV];
    lin = plin;
    foreach (x in reach)
        invariant prefix(plin, lin);
    {
        if (x != v && !(x in seen)) {
            lin += (sizeof(lin), x);
        }
    }
    lin += (sizeof(lin), v);
    return lin;
}

// whether every vertex of s but v is in view
fun Within(view: map[tV, tInfo], s: set[tV], v: tV): bool {
    var x: tV;
    foreach (x in s)
        invariant forall (y: tV) :: y in visited ==> y == v || y in view;
    {
        if (x != v && !(x in view)) {
            return false;
        }
    }
    return true;
}

// any of view's round r-1 vertices
fun Pick(view: map[tV, tInfo], r: int): set[tV] {
    var x: tV;
    var p: set[tV];
    foreach (x in keys(view))
        invariant forall (y: tV) :: y in p ==> y in view && y.round == r - 1;
    {
        if (x.round == r - 1 && $) {
            p += (x);
        }
    }
    return p;
}

// the nodes of p's vertices, all of round r-1
fun NodesOf(p: set[tV], r: int): set[machine] {
    var x: tV;
    var who: set[machine];
    foreach (x in p)
        invariant forall (n: machine) :: n in who ==> (node = n, round = r - 1) in p;
        invariant forall (y: tV) :: y in visited ==> y.node in who;
    {
        who += (x.node);
    }
    return who;
}

// NoLeaderVoteQuorum's nodes: those whose round r vertex in view doesn't reference the r-1 leader's
fun Skippers(view: map[tV, tInfo], r: int): set[machine] {
    var x: tV;
    var nv: set[machine];
    foreach (x in keys(view))
        invariant forall (n: machine) :: n in nv ==> (node = n, round = r) in view &&
            !(leaderV(r - 1) in view[(node = n, round = r)].parents);
    {
        if (x.round == r && !(leaderV(r - 1) in view[x].parents)) {
            nv += (x.node);
        }
    }
    return nv;
}

// what vertex v on parents p of nodes who carries
fun Build(view: map[tV, tInfo], v: tV, p: set[tV], who: set[machine]): tInfo {
    var info: tInfo;
    info.parents = p;
    info.who = who;
    info.reach = Reach(view, v, p);
    if (isLeaderV(v)) {
        info.prev = PreviousLeader(v, info.reach);
        info.plin = view[info.prev].lin;
        info.lin = Linearize(v, info.reach, info.plin, view[info.prev].reach);
    }
    return info;
}

machine Node {
    var round: int;
    var log: seq[tV];
    var top: tV;                    // the leader vertex log is Linearize of; Genesis for none
    var view: map[tV, tInfo];       // the vertices delivered
    var mine: map[int, tInfo];      // its vertices, per round

    start state Start {
        entry {
            var g: tInfo;
            var p: set[tV];
            var v: tV;
            g.reach += (default(tV));
            view[default(tV)] = g;
            p += (default(tV));
            v = (node = this, round = 1);
            send this, eMake, (v = v, info = Build(view, v, p, default(set[machine])), nv = default(set[machine]),
                votes = default(set[machine]));
            goto Making;
        }
    }
    state Running {
        on eVertex do (m: (v: tV, info: tInfo)) { Deliver(m); }
        on eAdvance do {
            if (Advance()) {
                goto Making;
            }
            if (round < maxRound()) {
                send this, eAdvance;
            }
        }
    }
    state Making {
        on eVertex do (m: (v: tV, info: tInfo)) { Deliver(m); }
        on eMake do (m: (v: tV, info: tInfo, nv: set[machine], votes: set[machine])) {
            round = m.v.round;
            if (round > 2 && isQuorum(m.votes)) { // commit the r-2 leader
                top = leaderV(round - 2);
                log = view[top].lin;
            }
            announce eLog, (node = this, round = round, log = log);
            Publish(m.v, m.info);
            if (round < maxRound()) {
                send this, eAdvance;
            }
            goto Running;
        }
    }

    fun Deliver(m: (v: tV, info: tInfo)) {
        if (m.v in view) {
            return;
        }
        if (Within(view, m.info.parents, m.v) && Within(view, m.info.reach, m.v)) {
            view[m.v] = m.info;
        } else {
            send this, eVertex, m;
        }
    }

    // pick any later round r and any quorum of round r-1 vertices it has, as the guards allow, and work out what its
    // vertex carries; it enters r, commits and sends the vertex next (eMake)
    fun Advance(): bool {
        var r: int;
        var x: tV;
        var p: set[tV];
        var who: set[machine];
        var votes: set[machine];    // the nodes of p whose vertex references the r-2 leader
        var skips: set[machine];    // and those whose vertex doesn't
        var nv: set[machine];
        var c: machine;
        var v: tV;
        if (round >= maxRound()) {
            return false;
        }
        r = round + 1 + choose(maxRound() - round);
        p = Pick(view, r);
        who = NodesOf(p, r);
        if (!isQuorum(who)) {
            return false;
        }
        if (r >= gst()) { // after GST, a vertex of every correct node
            foreach (c in correct())
                invariant forall (n: machine) :: n in visited ==> n in who;
            {
                if (!(c in who)) {
                    return false;
                }
            }
        }
        foreach (x in p)
            invariant forall (y: tV) :: y in p ==> y in view && y.round == r - 1;
            invariant forall (n: machine) :: n in votes ==> (node = n, round = r - 1) in p &&
                leaderV(r - 2) in view[(node = n, round = r - 1)].parents;
            invariant forall (y: tV) :: y in visited && leaderV(r - 2) in view[y].parents ==> y.node in votes;
            invariant votes != default(set[machine]) ==> leaderV(r - 2) in view;
            invariant forall (n: machine) :: n in skips ==> (node = n, round = r - 1) in p &&
                !(leaderV(r - 2) in view[(node = n, round = r - 1)].parents);
        {
            if (leaderV(r - 2) in view[x].parents) {
                votes += (x.node);
            } else {
                skips += (x.node);
            }
        }
        // an r-1 leader vertex that skips the r-2 leader needs a quorum of skips
        if (leaderV(r - 1) in p && !(leaderV(r - 2) in view[leaderV(r - 1)].parents) && !isQuorum(skips)) {
            return false;
        }
        // the leader references the r-1 leader, or a quorum of round r vertices, its own with them, don't
        if (leader(r) == this && !(leaderV(r - 1) in p)) {
            nv = Skippers(view, r);
            nv += (this);
            if (!isQuorum(nv)) {
                return false;
            }
        }
        v = (node = this, round = r);
        send this, eMake, (v = v, info = Build(view, v, p, who), nv = nv, votes = votes);
        return true;
    }

    fun Publish(v: tV, info: tInfo) {
        var n: machine;
        mine[v.round] = info;
        announce eMade, (v = v, info = info);
        send this, eVertex, (v = v, info = info);
        foreach (n in nodes())
            invariant forall new (e: event) :: e is eVertex;
            invariant forall new (e: eVertex) :: e.v == v && e.info == info;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in nodes();
        {
            if (n != this) {
                send n, eVertex, (v = v, info = info);
            }
        }
    }
}

machine Byzantine {
    var view: map[tV, tInfo];
    var mine: map[int, tInfo];      // its vertices, per round: it can't equivocate

    start state Start {
        entry {
            var g: tInfo;
            g.reach += (default(tV));
            view[default(tV)] = g;
            send this, eAct;
            goto Acting;
        }
    }
    state Acting {
        on eVertex do (m: (v: tV, info: tInfo)) { Deliver(m); }
        on eAct do {
            if (Act()) {
                goto Making;
            }
            if (sizeof(mine) < maxRound()) {
                send this, eAct;
            }
        }
    }
    state Making {
        on eVertex do (m: (v: tV, info: tInfo)) { Deliver(m); }
        on eMake do (m: (v: tV, info: tInfo, nv: set[machine], votes: set[machine])) {
            Publish(m.v, m.info);
            if (sizeof(mine) < maxRound()) {
                send this, eAct;
            }
            goto Acting;
        }
    }

    fun Deliver(m: (v: tV, info: tInfo)) {
        if (m.v in view) {
            return;
        }
        if (Within(view, m.info.parents, m.v) && Within(view, m.info.reach, m.v)) {
            view[m.v] = m.info;
        } else {
            send this, eVertex, m;
        }
    }

    // a vertex of any round it has none of, on any quorum of the vertices it has, as correct nodes would accept
    fun Act(): bool {
        var r: int;
        var p: set[tV];
        var who: set[machine];
        var nv: set[machine];
        var v: tV;
        r = 1 + choose(maxRound());
        if (r in mine) {
            return false;
        }
        if (r == 1) {
            p += (default(tV));
        } else {
            p = Pick(view, r);
            who = NodesOf(p, r);
            if (!isQuorum(who)) {
                return false;
            }
            if (leader(r) == this && !(leaderV(r - 1) in p)) {
                nv = Skippers(view, r);
                nv += (this);
                if (!isQuorum(nv)) {
                    return false;
                }
            }
        }
        v = (node = this, round = r);
        send this, eMake, (v = v, info = Build(view, v, p, who), nv = nv, votes = default(set[machine]));
        return true;
    }

    fun Publish(v: tV, info: tInfo) {
        var n: machine;
        mine[v.round] = info;
        announce eMade, (v = v, info = info);
        send this, eVertex, (v = v, info = info);
        foreach (n in nodes())
            invariant forall new (e: event) :: e is eVertex;
            invariant forall new (e: eVertex) :: e.v == v && e.info == info;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in nodes();
        {
            if (n != this) {
                send n, eVertex, (v = v, info = info);
            }
        }
    }
}

// TLA's vs and es: the vertices made, with what they carry. A vertex is made once
spec Dag observes eMade {
    var dag: map[tV, tInfo];
    start state Watching {
        on eMade do (m: (v: tV, info: tInfo)) {
            assert !(m.v in dag), "a vertex made twice";
            dag[m.v] = m.info;
        }
    }
}

init-condition forall (c: Node) :: c.round == 0 && c.view == default(map[tV, tInfo]) &&
    c.mine == default(map[int, tInfo]) && c.log == default(seq[tV]) && c.top == default(tV);
init-condition forall (b: Byzantine) :: b.view == default(map[tV, tInfo]) && b.mine == default(map[int, tInfo]);
init-condition Dag.dag == default(map[tV, tInfo]);

// n's round r+1 vertex references the r leader's (a vote), or doesn't (a skip)
pure vote(n: machine, r: int): bool = (node = n, round = r + 1) in Dag.dag &&
    leaderV(r) in Dag.dag[(node = n, round = r + 1)].parents;
pure skip(n: machine, r: int): bool = (node = n, round = r + 1) in Dag.dag &&
    !(leaderV(r) in Dag.dag[(node = n, round = r + 1)].parents);
// a quorum votes for the r leader: what a commit sees; a quorum skips it: it can never commit
pure committed(r: int): bool = exists (q: set[machine]) :: isQuorum(q) && forall (n: machine) :: n in q ==> vote(n, r);
pure blocked(r: int): bool = exists (q: set[machine]) :: isQuorum(q) && forall (n: machine) :: n in q ==> skip(n, r);
// a vertex two rounds above the round k leader vertex, or the round k + 1 leader vertex, doesn't reach it. Then a
// quorum skips it, but cvc5 carries one vertex over a step, not a quorum
pure passed(k: int): bool = exists (z: tV) :: z in Dag.dag && !(leaderV(k) in Dag.dag[z].reach) &&
    (z.round == k + 2 || (z.round == k + 1 && isLeaderV(z)));
pure prefix(a: seq[tV], b: seq[tV]): bool = sizeof(a) <= sizeof(b) &&
    forall (i: int) :: 0 <= i && i < sizeof(a) ==> a[i] == b[i];
// prefix at one index: over all i the same, but without a quantifier inside others
pure same(a: seq[tV], b: seq[tV], i: int): bool = 0 <= i && i < sizeof(a) ==> i < sizeof(b) && a[i] == b[i];
pure genesisInfo(i: tInfo): bool = i.parents == default(set[tV]) && sizeof(i.lin) == 0 &&
    forall (x: tV) :: x in i.reach == (x == default(tV));

// the constants' ASSUMEs, as the protocol uses them
Lemma system {
    invariant all_nodes: forall (m: machine) :: m in nodes() == (m is Node || m is Byzantine);
    invariant all_correct: forall (m: machine) :: m in correct() == m is Node;
    invariant bounds: 1 <= maxRound() && maxRound() <= 10000 && 0 <= gst();
    invariant leaders: leader(0) == default(machine) &&
        forall (r: int) :: 1 <= r && r <= maxRound() ==> leader(r) is Node || leader(r) is Byzantine;
    invariant quorum_nodes: forall (q: set[machine], m: machine) :: isQuorum(q) && m in q ==>
        m is Node || m is Byzantine;
    invariant correct_quorum: isQuorum(correct());
    invariant monotone: forall (q: set[machine], s: set[machine]) :: isQuorum(q) &&
        (forall (m: machine) :: m in q ==> m in s) && (forall (m: machine) :: m in s ==> m in nodes()) ==> isQuorum(s);
    invariant quorums_meet: forall (q: set[machine], p: set[machine]) :: isQuorum(q) && isQuorum(p) ==>
        exists (c: Node) :: c in q && c in p;
    invariant member: forall (q: set[machine]) :: isQuorum(q) ==> exists (c: Node) :: c in q;
    invariant no_empty: !isQuorum(default(set[machine]));
}
// who sends what to whom; a node's own events
Lemma routing {
    invariant advance_to: forall (e: eAdvance, m: machine) :: sent e && e targets m ==> m is Node;
    invariant act_to: forall (e: eAct, m: machine) :: sent e && e targets m ==> m is Byzantine;
    invariant vertex_to: forall (e: eVertex, m: machine) :: sent e && e targets m ==> m is Node || m is Byzantine;
    invariant make_to: forall (e: eMake, m: machine) :: sent e && e targets m ==> m is Node || m is Byzantine;
}
// A node takes one step of its own at a time: eAdvance (eAct) while it runs, eMake while it makes
Lemma steps {
    invariant start_n: forall (c: Node) :: c is Start ==> c.round == 0 && c.mine == default(map[int, tInfo]);
    invariant rounds_n: forall (c: Node) :: 0 <= c.round && c.round <= maxRound() && (c is Running ==> 1 <= c.round);
    invariant make_round: forall (e: eMake) :: sent e ==> 1 <= e.v.round && e.v.round <= maxRound();
    invariant advance_n: forall (e: eAdvance, f: eAdvance, c: Node) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f && c is Running;
    invariant make_n: forall (e: eMake, f: eMake, c: Node) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f && c is Making;
    invariant act_b: forall (e: eAct, f: eAct, b: Byzantine) :: inflight e && inflight f && e targets b &&
        f targets b ==> e == f && b is Acting;
    invariant make_b: forall (e: eMake, f: eMake, b: Byzantine) :: inflight e && inflight f && e targets b &&
        f targets b ==> e == f && b is Making;
}
// What a node's own pending eMake carries: the guards it checked on its view, and what Build gives, which only grows.
// Parents: of round r-1 in view, Genesis for round 1, of a quorum of nodes who
pure picked(view: map[tV, tInfo], v: tV, i: tInfo): bool = 1 <= v.round && v.round <= maxRound() &&
    (forall (y: tV) :: y in i.parents ==> y in view && y.round == v.round - 1) &&
    (v.round == 1 ==> default(tV) in i.parents) &&
    (2 <= v.round ==> isQuorum(i.who) &&
        forall (n: machine) :: n in i.who ==> (node = n, round = v.round - 1) in i.parents);
// the leader's NoLeaderVoteQuorum, its own vertex with them
pure skipped(view: map[tV, tInfo], v: tV, i: tInfo, nv: set[machine]): bool =
    2 <= v.round && isLeaderV(v) && !(leaderV(v.round - 1) in i.parents) ==> isQuorum(nv) &&
    forall (n: machine) :: n in nv ==> n == v.node || ((node = n, round = v.round) in view &&
        !(leaderV(v.round - 1) in view[(node = n, round = v.round)].parents));
// after GST a correct node's parents have every correct node's vertex; votes are those voting for the r-2 leader
pure synced(v: tV, i: tInfo): bool = 2 <= v.round && gst() <= v.round ==>
    forall (d: Node) :: (node = d, round = v.round - 1) in i.parents;
pure voted(view: map[tV, tInfo], v: tV, i: tInfo, votes: set[machine]): bool =
    (forall (n: machine) :: n in votes ==> (node = n, round = v.round - 1) in i.parents &&
        leaderV(v.round - 2) in view[(node = n, round = v.round - 1)].parents) &&
    (forall (y: tV) :: y in i.parents && leaderV(v.round - 2) in view[y].parents ==> y.node in votes) &&
    (votes != default(set[machine]) ==> leaderV(v.round - 2) in view);
// what v reaches: itself and what its parents do
pure reached(view: map[tV, tInfo], v: tV, i: tInfo): bool = v in i.reach &&
    (forall (y: tV) :: y in i.reach ==> y == v || y in view) &&
    (forall (q: tV, y: tV) :: q in i.parents && y in view[q].reach ==> y in i.reach) &&
    (forall (y: tV) :: y in i.reach ==> y == v || exists (q: tV) :: q in i.parents && y in view[q].reach);
// a leader vertex's PreviousLeader
pure previous(view: map[tV, tInfo], v: tV, i: tInfo): bool = isLeaderV(v) ==> isLeaderV(i.prev) &&
    0 <= i.prev.round && i.prev.round < v.round && (i.prev == default(tV) || i.prev in i.reach) && i.prev in view &&
    (forall (y: tV) :: y in i.reach && isLeaderV(y) && y.round < v.round ==> y.round <= i.prev.round);
// and its Linearize
pure linearized(view: map[tV, tInfo], v: tV, i: tInfo): bool = isLeaderV(v) ==> i.prev in view &&
    view[i.prev].lin == i.plin && prefix(i.plin, i.lin) && 1 <= sizeof(i.lin) && i.lin[sizeof(i.lin) - 1] == v;
Lemma making {
    // a correct node's own vertices are of its round or before, so past GST it can't skip a round
    invariant own_sent_n: forall (e: eVertex, c: Node) :: sent e && e.v.node == c ==> e.v.round <= c.round;
    invariant own_view_n: forall (c: Node, x: tV) :: x in c.view && x.node == c ==> x.round <= c.round;
    invariant nojump_n: forall (e: eMake, c: Node) :: inflight e && e targets c && gst() <= e.v.round &&
        2 <= e.v.round ==> e.v.round == c.round + 1;
    invariant mine_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> e.v.node == c && c.round < e.v.round;
    invariant picked_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> picked(c.view, e.v, e.info);
    invariant skipped_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> skipped(c.view, e.v, e.info, e.nv);
    invariant synced_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> synced(e.v, e.info);
    invariant voted_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> voted(c.view, e.v, e.info, e.votes);
    invariant reached_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> reached(c.view, e.v, e.info);
    invariant previous_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==> previous(c.view, e.v, e.info);
    invariant mine_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==> e.v.node == b &&
        !(e.v.round in b.mine);
    invariant picked_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==> picked(b.view, e.v, e.info);
    invariant skipped_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==>
        skipped(b.view, e.v, e.info, e.nv);
    invariant reached_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==> reached(b.view, e.v, e.info);
    invariant previous_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==>
        previous(b.view, e.v, e.info);
}
// The DAG: each vertex made once by its node, in a round of R, on round r-1 parents made before; a vertex sent is one
Lemma dag {
    invariant made_n: forall (c: Node, x: tV) :: x in Dag.dag && x.node == c ==> x.round in c.mine &&
        c.mine[x.round] == Dag.dag[x] && x.round <= c.round;
    invariant made_b: forall (b: Byzantine, x: tV) :: x in Dag.dag && x.node == b ==> x.round in b.mine &&
        b.mine[x.round] == Dag.dag[x];
    invariant maker: forall (x: tV) :: x in Dag.dag ==> (x.node is Node || x.node is Byzantine) &&
        1 <= x.round && x.round <= maxRound();
    invariant sent_made: forall (e: eVertex) :: sent e ==> e.v in Dag.dag && Dag.dag[e.v] == e.info;
    invariant parents: forall (x: tV, p: tV) :: x in Dag.dag && p in Dag.dag[x].parents ==> p.round == x.round - 1 &&
        p in Dag.dag[x].reach && (p == default(tV) || p in Dag.dag);
    invariant reach_self: forall (x: tV) :: x in Dag.dag ==> x in Dag.dag[x].reach;
    invariant reach_made: forall (x: tV, z: tV) :: x in Dag.dag && z in Dag.dag[x].reach ==> z == default(tV) ||
        z in Dag.dag;
    invariant reach_up: forall (x: tV, y: tV, z: tV) :: x in Dag.dag && y in Dag.dag[x].parents && y in Dag.dag &&
        z in Dag.dag[y].reach ==> z in Dag.dag[x].reach;
    invariant reach_down: forall (x: tV, z: tV) :: x in Dag.dag && z in Dag.dag[x].reach ==> z == x ||
        z == default(tV) || exists (y: tV) :: y in Dag.dag[x].parents && y in Dag.dag && z in Dag.dag[y].reach;
    invariant quorum: forall (x: tV) :: x in Dag.dag && 2 <= x.round ==> isQuorum(Dag.dag[x].who) &&
        forall (n: machine) :: n in Dag.dag[x].who ==> (node = n, round = x.round - 1) in Dag.dag[x].parents;
    invariant prev: forall (x: tV) :: x in Dag.dag && isLeaderV(x) ==> isLeaderV(Dag.dag[x].prev) &&
        0 <= Dag.dag[x].prev.round && Dag.dag[x].prev.round < x.round &&
        (Dag.dag[x].prev == default(tV) || Dag.dag[x].prev in Dag.dag[x].reach) &&
        forall (y: tV) :: y in Dag.dag[x].reach && isLeaderV(y) && y.round < x.round ==>
            y.round <= Dag.dag[x].prev.round;
}
// A leader vertex's Linearize extends its PreviousLeader's and ends with it
Lemma lins {
    invariant linearized_n: forall (e: eMake, c: Node) :: inflight e && e targets c ==>
        linearized(c.view, e.v, e.info);
    invariant linearized_b: forall (e: eMake, b: Byzantine) :: inflight e && e targets b ==>
        linearized(b.view, e.v, e.info);
    invariant grows_n: forall (e: eMake, c: Node, i: int) :: inflight e && e targets c && isLeaderV(e.v) ==>
        same(e.info.plin, e.info.lin, i);
    invariant grows_b: forall (e: eMake, b: Byzantine, i: int) :: inflight e && e targets b && isLeaderV(e.v) ==>
        same(e.info.plin, e.info.lin, i);
    invariant plin: forall (x: tV, i: int) :: x in Dag.dag && isLeaderV(x) ==>
        same(Dag.dag[x].plin, Dag.dag[x].lin, i);
    invariant plin_size: forall (x: tV) :: x in Dag.dag && isLeaderV(x) ==>
        sizeof(Dag.dag[x].plin) <= sizeof(Dag.dag[x].lin);
    invariant linked: forall (x: tV) :: x in Dag.dag && isLeaderV(x) && Dag.dag[x].prev in Dag.dag ==>
        Dag.dag[Dag.dag[x].prev].lin == Dag.dag[x].plin;
    invariant prev: forall (x: tV, i: int) :: x in Dag.dag && isLeaderV(x) && Dag.dag[x].prev in Dag.dag ==>
        same(Dag.dag[Dag.dag[x].prev].lin, Dag.dag[x].lin, i);
    invariant prev_size: forall (x: tV) :: x in Dag.dag && isLeaderV(x) && Dag.dag[x].prev in Dag.dag ==>
        sizeof(Dag.dag[Dag.dag[x].prev].lin) <= sizeof(Dag.dag[x].lin);
    invariant last: forall (x: tV) :: x in Dag.dag && isLeaderV(x) ==> 1 <= sizeof(Dag.dag[x].lin) &&
        Dag.dag[x].lin[sizeof(Dag.dag[x].lin) - 1] == x;
}
// A view holds Genesis and is closed under reach and parents
Lemma views {
    invariant genesis_n: forall (c: Node) :: !(c is Start) ==> default(tV) in c.view &&
        genesisInfo(c.view[default(tV)]);
    invariant closed_n: forall (c: Node, x: tV, y: tV) :: x in c.view && y in c.view[x].reach ==> y in c.view;
    invariant parents_n: forall (c: Node, x: tV, y: tV) :: x in c.view && y in c.view[x].parents ==> y in c.view;
    invariant genesis_b: forall (b: Byzantine) :: !(b is Start) ==> default(tV) in b.view &&
        genesisInfo(b.view[default(tV)]);
    invariant closed_b: forall (b: Byzantine, x: tV, y: tV) :: x in b.view && y in b.view[x].reach ==> y in b.view;
    invariant parents_b: forall (b: Byzantine, x: tV, y: tV) :: x in b.view && y in b.view[x].parents ==> y in b.view;
}
// and vertices as made
Lemma seen {
    invariant made_n: forall (c: Node, x: tV) :: x in c.view && x != default(tV) ==> x in Dag.dag &&
        c.view[x] == Dag.dag[x];
    invariant made_b: forall (b: Byzantine, x: tV) :: x in b.view && x != default(tV) ==> x in Dag.dag &&
        b.view[x] == Dag.dag[x];
}

// Sailfish's reasons. After GST a correct node's vertex references every correct node's of the round before
Lemma synchrony {
    invariant all_after_gst: forall (x: tV, c: Node) :: x in Dag.dag && x.node is Node && gst() <= x.round &&
        2 <= x.round ==> (node = c, round = x.round - 1) in Dag.dag[x].parents;
}
// A leader vertex that skips the leader before has a quorum skipping it too
Lemma leader_rule {
    invariant skipped: forall (x: tV) :: x in Dag.dag && isLeaderV(x) && 2 <= x.round &&
        !(leaderV(x.round - 1) in Dag.dag[x].parents) ==> blocked(x.round - 1);
}
// A vertex two rounds above a leader vertex it doesn't reach has a quorum of parents that skip it; one further up, a
// parent that doesn't reach it either
Lemma skips {
    invariant next_skip: forall (x: tV, k: int, n: machine) :: x in Dag.dag && 1 <= k && k + 2 == x.round &&
        n in Dag.dag[x].who && !(leaderV(k) in Dag.dag[x].reach) ==> skip(n, k);
    invariant far_parent: forall (x: tV, k: int) :: x in Dag.dag && 1 <= k && k + 2 < x.round &&
        !(leaderV(k) in Dag.dag[x].reach) ==> exists (y: tV) :: y in Dag.dag && y.round == x.round - 1 &&
        !(leaderV(k) in Dag.dag[y].reach);
}
// So a vertex two rounds or more above a leader vertex reaches it, unless its round is passed
Lemma reaching {
    invariant far: forall (x: tV, k: int) :: x in Dag.dag && 1 <= k && k + 2 <= x.round &&
        !(leaderV(k) in Dag.dag[x].reach) ==> passed(k);
}
// No committed leader vertex is passed: the quorum that votes for it and the one that skips it share a node, which has
// one vertex in a round
Lemma unpassed {
    invariant no_vote: forall (r: int, z: tV, n: machine) :: 1 <= r && z in Dag.dag && z.round == r + 2 &&
        !(leaderV(r) in Dag.dag[z].reach) && n in Dag.dag[z].who ==> !vote(n, r);
    invariant above: forall (r: int, z: tV) :: 1 <= r && z in Dag.dag && z.round == r + 2 &&
        !(leaderV(r) in Dag.dag[z].reach) ==> !committed(r);
    invariant next: forall (r: int, z: tV) :: 1 <= r && z in Dag.dag && z.round == r + 1 && isLeaderV(z) &&
        !(leaderV(r) in Dag.dag[z].reach) ==> !committed(r);
    invariant never: forall (r: int) :: 1 <= r && committed(r) ==> !passed(r);
}
// Each leader between a leader vertex and its PreviousLeader is passed
Lemma below {
    invariant between: forall (x: tV, k: int) :: x in Dag.dag && isLeaderV(x) && Dag.dag[x].prev.round < k &&
        k < x.round && 1 <= k ==> passed(k);
}
// A later leader vertex's Linearize extends an earlier one's, unless the earlier round is passed: the later one's
// PreviousLeader is the earlier one, or reaches it (through) and so extends it (size, at)
Lemma chain {
    invariant unreached: forall (x: tV, y: tV) :: x in Dag.dag && y in Dag.dag && isLeaderV(x) && isLeaderV(y) &&
        1 <= x.round && x.round < y.round && !(x in Dag.dag[y].reach) ==> passed(x.round);
    invariant through: forall (x: tV, y: tV) :: x in Dag.dag && y in Dag.dag && isLeaderV(x) && isLeaderV(y) &&
        1 <= x.round && x.round < y.round && x in Dag.dag[y].reach ==> passed(x.round) || Dag.dag[y].prev == x ||
        (Dag.dag[y].prev in Dag.dag && isLeaderV(Dag.dag[y].prev) && x.round < Dag.dag[y].prev.round &&
        Dag.dag[y].prev.round < y.round && x in Dag.dag[Dag.dag[y].prev].reach);
    invariant size: forall (x: tV, y: tV) :: x in Dag.dag && y in Dag.dag && isLeaderV(x) && isLeaderV(y) &&
        1 <= x.round && x.round < y.round && x in Dag.dag[y].reach ==> passed(x.round) ||
        sizeof(Dag.dag[x].lin) <= sizeof(Dag.dag[y].lin);
    invariant at: forall (x: tV, y: tV, i: int) :: x in Dag.dag && y in Dag.dag && isLeaderV(x) && isLeaderV(y) &&
        1 <= x.round && x.round < y.round && x in Dag.dag[y].reach && 0 <= i && i < sizeof(Dag.dag[x].lin) ==>
        passed(x.round) || Dag.dag[x].lin[i] == Dag.dag[y].lin[i];
    invariant extends: forall (x: tV, y: tV, i: int) :: x in Dag.dag && y in Dag.dag && isLeaderV(x) &&
        isLeaderV(y) && 1 <= x.round && x.round < y.round ==> passed(x.round) ||
        same(Dag.dag[x].lin, Dag.dag[y].lin, i);
}
// A log is Linearize of top, a committed leader vertex, so of two logs one extends the other
Lemma logs {
    invariant top: forall (c: Node) :: (c.top == default(tV) && sizeof(c.log) == 0) || (c.top in Dag.dag &&
        isLeaderV(c.top) && 1 <= c.top.round && c.log == Dag.dag[c.top].lin);
    invariant empty: forall (c: Node) :: c.top.round < 1 ==> sizeof(c.log) == 0;
    invariant held: forall (c: Node) :: 1 <= c.top.round ==> c.log == Dag.dag[c.top].lin;
    invariant commit: forall (c: Node) :: c.top == default(tV) || committed(c.top.round);
    invariant kept: forall (c: Node) :: c.top == default(tV) || !passed(c.top.round);
    invariant one_top: forall (c: Node, d: Node) :: c.top.round == d.top.round ==> c.top == d.top;
    invariant tops: forall (c: Node, d: Node, i: int) :: 1 <= c.top.round && c.top.round < d.top.round ==>
        same(Dag.dag[c.top].lin, Dag.dag[d.top].lin, i);
}
// Past GST every correct node votes for a correct leader, so a node two rounds on has committed it or a later one
Lemma live {
    invariant referenced: forall (e: eMake, c: Node, d: Node) :: inflight e && e targets c && 3 <= e.v.round &&
        gst() <= e.v.round - 2 && leader(e.v.round - 2) is Node ==>
        (node = d, round = e.v.round - 1) in e.info.parents && (node = d, round = e.v.round - 1) in Dag.dag &&
        leaderV(e.v.round - 2) in Dag.dag[(node = d, round = e.v.round - 1)].parents;
    invariant voters: forall (e: eMake, c: Node, d: Node) :: inflight e && e targets c && 3 <= e.v.round &&
        gst() <= e.v.round - 2 && leader(e.v.round - 2) is Node ==> d in e.votes;
    invariant voters_nodes: forall (e: eMake, c: Node, n: machine) :: inflight e && e targets c && 3 <= e.v.round &&
        n in e.votes ==> n in nodes();
    invariant votes: forall (e: eMake, c: Node) :: inflight e && e targets c && 3 <= e.v.round &&
        gst() <= e.v.round - 2 && leader(e.v.round - 2) is Node ==> isQuorum(e.votes);
    invariant all_vote: forall (c: Node, d: Node, r: int) :: 1 <= r && gst() <= r && leader(r) is Node &&
        r + 2 <= c.round ==> vote(d, r) && leaderV(r) in Dag.dag;
    invariant top: forall (c: Node, r: int) :: 1 <= r && gst() <= r && leader(r) is Node && r + 2 <= c.round ==>
        r <= c.top.round;
    invariant commits: forall (c: Node, r: int) :: 1 <= r && gst() <= r && leader(r) is Node && r + 2 <= c.round ==>
        committed(r);
    invariant kept: forall (c: Node, r: int) :: 1 <= r && gst() <= r && leader(r) is Node && r + 2 <= c.round ==>
        !passed(r);
    invariant holds: forall (c: Node, r: int, i: int) :: 1 <= r && gst() <= r && leader(r) is Node &&
        r + 2 <= c.round ==> leaderV(r) in Dag.dag && same(Dag.dag[leaderV(r)].lin, c.log, i);
}

Theorem TypeOK {
    invariant vertices: forall (x: tV) :: x in Dag.dag ==> x.node in nodes() && 1 <= x.round;
    invariant edges: forall (x: tV, p: tV) :: x in Dag.dag && p in Dag.dag[x].parents ==> p.round == x.round - 1 &&
        (p == default(tV) || p in Dag.dag);
    invariant rounds: forall (c: Node) :: 0 <= c.round;
}
Theorem Agreement {
    invariant compatible: forall (c: Node, d: Node, i: int) :: 0 <= i && i < sizeof(c.log) && i < sizeof(d.log) ==>
        c.log[i] == d.log[i];
}
Theorem Liveness {
    invariant logged: forall (c: Node, r: int) :: 1 <= r && r <= maxRound() && gst() <= r && leader(r) is Node &&
        r + 2 <= c.round ==> exists (i: int) :: 0 <= i && i < sizeof(c.log) && c.log[i] == leaderV(r);
}

// TLCSailfish1.cfg: INVARIANTS TypeOK Agreement Liveness for 3 nodes, one Byzantine, rounds 1..5, GST 3; here any.
// Each prove takes only the premises it needs: with all of them cvc5 times out
Proof TLCSailfish1_cfg {
    prove system;
    prove routing, steps using system;
    prove views using system, routing, steps;
    prove making using system, routing, steps, views;
    prove dag, seen using system, routing, steps, views, making;
    prove synchrony using system, steps, making, dag, seen;
    prove leader_rule using system, steps, making_mine_n, making_mine_b, making_skipped_n, making_skipped_b,
        dag_maker, seen;
    prove TypeOK using system_all_nodes, dag_maker, dag_parents, steps_rounds_n;
    prove lins_linearized_n, lins_linearized_b using system, routing, steps, views, making;
    prove lins_grows_n, lins_grows_b using lins_linearized_n, lins_linearized_b;
    prove lins_plin using lins_grows_n, lins_grows_b;
    prove lins_plin_size using lins_linearized_n, lins_linearized_b;
    prove lins_linked using lins_linearized_n, lins_linearized_b, dag_maker, dag_prev, dag_reach_made, seen;
    prove lins_prev using lins_plin, lins_linked;
    prove lins_prev_size using lins_plin_size, lins_linked;
    prove lins_last using lins_linearized_n, lins_linearized_b, routing, steps, making;
    prove skips using dag, system_member;
    prove reaching using skips, dag_maker;
    prove unpassed_no_vote using skips_next_skip;
    prove unpassed_above using unpassed_no_vote, system_quorums_meet, dag_quorum;
    prove unpassed_next using system_quorums_meet, dag_parents, leader_rule;
    prove unpassed_never using unpassed_above, unpassed_next;
    prove below using reaching, dag_prev;
    prove chain_unreached using reaching, dag_maker;
    prove chain_through using chain_unreached, below, dag_prev, dag_reach_made, dag_maker;
    prove chain_size using chain_through, lins_prev_size, dag_reach_made;
    prove chain_at using chain_through, chain_size, lins_prev, dag_reach_made;
    prove chain_extends using chain_unreached, chain_size, chain_at;
    prove logs_top using making_voted_n, making_picked_n, dag_maker, seen, system_no_empty, steps_rounds_n;
    prove logs_empty, logs_held, logs_one_top using logs_top;
    prove logs_commit using logs_top, making_voted_n, making_picked_n, dag_maker, seen, system_no_empty;
    prove logs_kept using logs_top, logs_commit, unpassed;
    prove logs_tops using logs_top, logs_kept, chain_extends;
    prove Agreement using logs_empty, logs_held, logs_one_top, logs_tops;
    prove live_referenced using making_synced_n, making_picked_n, synchrony, seen;
    prove live_voters using live_referenced, making_voted_n, making_picked_n, seen;
    prove live_voters_nodes using making_voted_n, making_picked_n, seen, dag_maker, system_all_nodes;
    prove live_votes using live_voters, live_voters_nodes, system_monotone, system_correct_quorum, system_all_correct;
    prove live_all_vote using making_synced_n, making_nojump_n, making_picked_n, synchrony, seen, dag_maker,
        dag_parents, steps_rounds_n;
    prove live_top using live_votes, logs_top, making_nojump_n, making_mine_n, steps_rounds_n;
    prove live_commits using live_all_vote, system_correct_quorum, system_all_correct;
    prove live_kept using live_commits, unpassed;
    prove live_holds using live_all_vote, live_top, live_kept, logs_top, chain_extends;
    prove Liveness using live_holds, live_all_vote, lins_last;
}

// TLCSailfish2.cfg: not translated: the same invariants for 4 nodes, quorums of 3, GST 6 (Liveness vacuous), which
// TLCSailfish1_cfg's proof, for any nodes, quorums and GST, covers; PTst checks its world
