// LamportMutex.tla as P: Lamport's distributed mutual exclusion, a Proc machine per process, any number of them. TLA's
// clock[p], ack[p] and req[p][p] are p's clock, acked and mine; req[p][q] is told[q]. Its network's req, ack and rel
// messages are eRequest, eAck and eRelease. Its process steps are events p sends itself: Request eTry, Enter eEnter
// once all acked (Ready) and again after each message while a request p knows of comes first (Behind), Exit eExit as
// it enters. P differs: TLA's channels are FIFO, P's proof delivers in any order. So every message carries its
// sender's request (mine) with ver, the number of the sender's Request and Exit steps so far, and the receiver keeps
// the newest: a release overtaken by the next request, or a request overtaken by an ack sent after it, then changes
// nothing. An ack thus also tells what TLA's FIFO order did: whether its sender requested before it.

event eTry;              // Request(p): p's own step
event eEnter;            // Enter(p), once all acked
event eExit: (p: Proc);  // Exit(p), sent as p enters
event eRequest: (from: Proc, ver: int, req: int);
event eAck: (from: Proc, ver: int, req: int);
event eRelease: (from: Proc, ver: int, req: int);

pure procs(): set[machine]; // Proc
pure id(p: Proc): int;      // ties between equal clocks go to the smaller id
init-condition forall (m: machine) :: m in procs() == (m is Proc);
init-condition forall (p: Proc, q: Proc) :: p != q ==> id(p) != id(q);

machine Proc {
    var clock: int;
    var mine: int; // req[self][self]: the clock of its request, 0 if none
    var ver: int;  // Request and Exit steps so far: orders what others are told of mine
    var told: map[Proc, (ver: int, req: int)]; // req[self][q], as of q's ver
    var acked: set[machine];

    start state Start {
        entry {
            clock = 1;
            send this, eTry;
            goto Idle;
        }
    }
    state Idle {
        on eTry do {
            var q: machine;
            var asked: set[machine];
            ver = ver + 1;
            mine = clock;
            acked = default(set[machine]);
            acked += (this);
            foreach (q in procs())
                invariant forall new (e: event) :: e is eRequest;
                invariant forall new (e: eRequest) :: e.from == this && e.ver == ver && e.req == mine;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in asked;
                invariant forall (m: machine) :: m in asked ==> m is Proc && m != this;
                invariant forall new (e: eRequest) :: forall new (f: eRequest) :: forall (m: machine) ::
                    e targets m && f targets m ==> e == f;
            {
                if (q != this && !(q in asked)) {
                    send q, eRequest, (from = this, ver = ver, req = mine);
                    asked += (q);
                }
            }
            Acked();
        }
        on eRequest do (m: (from: Proc, ver: int, req: int)) { Receive(m); }
        on eRelease do (m: (from: Proc, ver: int, req: int)) { Learn(m); }
    }
    state Waiting { // for acks
        on eRequest do (m: (from: Proc, ver: int, req: int)) { Receive(m); }
        on eAck do (m: (from: Proc, ver: int, req: int)) {
            Learn(m);
            acked += (m.from);
            Acked();
        }
        on eRelease do (m: (from: Proc, ver: int, req: int)) { Learn(m); }
    }
    state Ready { // acked by all: Enter is its own step
        defer eRequest, eRelease;
        on eEnter do { Enter(); }
    }
    state Behind { // a request it knows of comes first: try again once it learns more
        on eRequest do (m: (from: Proc, ver: int, req: int)) {
            Receive(m);
            send this, eEnter;
            goto Ready;
        }
        on eRelease do (m: (from: Proc, ver: int, req: int)) {
            Learn(m);
            send this, eEnter;
            goto Ready;
        }
    }
    state Critical {
        on eRequest do (m: (from: Proc, ver: int, req: int)) { Receive(m); }
        on eRelease do (m: (from: Proc, ver: int, req: int)) { Learn(m); }
        on eExit do {
            var q: machine;
            var asked: set[machine];
            ver = ver + 1;
            mine = 0;
            acked = default(set[machine]);
            foreach (q in procs())
                invariant forall new (e: event) :: e is eRelease;
                invariant forall new (e: eRelease) :: e.from == this && e.ver == ver && e.req == 0;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m is Proc && m != this;
            {
                if (q != this) {
                    send q, eRelease, (from = this, ver = ver, req = 0);
                }
            }
            send this, eTry;
            goto Idle;
        }
    }

    // keeps what m says of its sender's request if it is newer than what this was told
    fun Learn(m: (from: Proc, ver: int, req: int)) {
        if (!(m.from in told)) {
            told[m.from] = (ver = m.ver, req = m.req);
        } else if (m.ver > told[m.from].ver) {
            told[m.from] = (ver = m.ver, req = m.req);
        }
    }
    // ReceiveRequest: learn it, move the clock past it, acknowledge
    fun Receive(m: (from: Proc, ver: int, req: int)) {
        Learn(m);
        if (m.req > clock) {
            clock = m.req + 1;
        } else {
            clock = clock + 1;
        }
        send m.from, eAck, (from = this, ver = ver, req = mine);
    }
    fun Acked() {
        if (acked == procs()) {
            send this, eEnter;
            goto Ready;
        }
        goto Waiting;
    }
    // Enter: once this beats every request it knows of
    fun Enter() {
        var q: machine;
        var ahead: set[machine];
        foreach (q in procs())
            invariant forall (p: Proc) :: p in ahead ==> p == this || beats(this, p);
            invariant forall (m: machine) :: m in ahead ==> m is Proc;
        {
            if (q == this || Beats(q as Proc)) {
                ahead += (q);
            }
        }
        if (ahead == procs()) {
            send this, eExit, (p = this,);
            goto Critical;
        }
        goto Behind;
    }
    // beats(this, q), which only proofs can call
    fun Beats(q: Proc): bool {
        return !(q in told) || told[q].req == 0 || mine < told[q].req || (mine == told[q].req && id(this) < id(q));
    }
}
init-condition forall (p: Proc) :: p.clock == 0 && p.mine == 0 && p.ver == 0 &&
    p.told == default(map[Proc, (ver: int, req: int)]) && p.acked == default(set[machine]);

// beats(p, q): p's request comes before the one it knows of q's, if any
pure beats(p: Proc, q: Proc): bool = !(q in p.told) || p.told[q].req == 0 || p.mine < p.told[q].req ||
    (p.mine == p.told[q].req && id(p) < id(q));
pure requesting(p: Proc): bool = p is Waiting || p is Ready || p is Behind || p is Critical;
pure allAcked(p: Proc): bool = p is Ready || p is Behind || p is Critical;

Lemma setup {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc);
    invariant ids: forall (p: Proc, q: Proc) :: p != q ==> id(p) != id(q);
}
// Messages go between distinct processes; a process's own steps go to itself, one at a time
Lemma routing {
    invariant req_to: forall (e: eRequest, m: machine) :: sent e && e targets m ==> e.from is Proc && m is Proc &&
        m != e.from;
    invariant ack_to: forall (e: eAck, m: machine) :: sent e && e targets m ==> e.from is Proc && m is Proc &&
        m != e.from;
    invariant rel_to: forall (e: eRelease, m: machine) :: sent e && e targets m ==> e.from is Proc && m is Proc &&
        m != e.from && e.req == 0;
    invariant try_to: forall (e: eTry, m: machine) :: inflight e && e targets m ==> m is Proc && m is Idle;
    invariant enter_to: forall (e: eEnter, m: machine) :: inflight e && e targets m ==> m is Proc && m is Ready;
    invariant exit_to: forall (e: eExit, m: machine) :: inflight e && e targets m ==> m is Proc && m is Critical;
    invariant one_try: forall (e: eTry, f: eTry, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant one_enter: forall (e: eEnter, f: eEnter, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant one_exit: forall (e: eExit, f: eExit, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
}
// What a process holds of its own request, and that what it says or is told of another's is a past one
Lemma requests {
    invariant starting: forall (p: Proc) :: p is Start ==>
        p.clock == 0 && p.ver == 0 && p.mine == 0 && sizeof(p.acked) == 0;
    invariant clocked: forall (p: Proc) :: !(p is Start) ==> p.clock >= 1;
    invariant idle: forall (p: Proc) :: p is Idle ==> p.mine == 0 && sizeof(p.acked) == 0;
    invariant own: forall (p: Proc) :: requesting(p) ==> p.mine >= 1 && p in p.acked;
    invariant acks: forall (p: Proc, m: machine) :: m in p.acked ==> m is Proc;
    invariant req_past: forall (e: eRequest, q: Proc) :: sent e && e.from == q ==>
        e.req >= 1 && e.ver <= q.ver && (e.ver == q.ver ==> e.req == q.mine);
    invariant ack_past: forall (e: eAck, q: Proc) :: sent e && e.from == q ==>
        e.req >= 0 && e.ver <= q.ver && (e.ver == q.ver ==> e.req == q.mine);
    invariant rel_past: forall (e: eRelease, q: Proc) :: sent e && e.from == q ==>
        e.ver <= q.ver && (e.ver == q.ver ==> e.req == q.mine);
    invariant told_past: forall (p: Proc, q: Proc) :: q in p.told ==>
        p.told[q].req >= 0 && p.told[q].ver <= q.ver && (p.told[q].ver == q.ver ==> p.told[q].req == q.mine);
}
// A request is answered once: on its way, then its ack, then the sender counts it
Lemma one_at_a_time {
    invariant req_current: forall (e: eRequest, p: Proc) :: inflight e && e.from == p ==>
        p is Waiting && e.ver == p.ver && e.req == p.mine;
    invariant req_unacked: forall (e: eRequest, q: Proc) :: inflight e && e targets q ==> !(q in e.from.acked);
    invariant req_one: forall (e: eRequest, f: eRequest, q: Proc) :: inflight e && inflight f && e targets q &&
        f targets q && e.from == f.from ==> e == f;
    invariant ack_waiting: forall (e: eAck, p: Proc) :: inflight e && e targets p ==> p is Waiting &&
        !(e.from in p.acked);
    invariant ack_one: forall (e: eAck, f: eAck, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p && e.from == f.from ==> e == f;
    invariant req_or_ack: forall (e: eRequest, f: eAck, p: Proc) :: inflight e && inflight f && e.from == p &&
        f targets p ==> !(e targets f.from);
    invariant all_acked: forall (p: Proc, q: Proc) :: allAcked(p) ==> q in p.acked;
}

// what q says of its requests after its version v comes later than p's request
pure after(q: Proc, v: int, p: Proc): bool = (q.ver > v ==> q.mine == 0 || q.mine > p.mine) &&
    (forall (f: eRequest) :: sent f && f.from == q && f.ver > v ==> f.req > p.mine) &&
    (forall (f: eAck) :: sent f && f.from == q && f.ver > v ==> f.req == 0 || f.req > p.mine);

// TLA's ClockInv over messages: q acknowledged p's request once it knew it, with its clock past it, and anything q
// requests after that comes later
Theorem Acks {
    invariant knows: forall (p: Proc, q: Proc) :: requesting(p) && q != p && (q in p.acked ||
        exists (e: eAck) :: inflight e && e targets p && e.from == q) ==>
        p in q.told && q.told[p].ver == p.ver && q.told[p].req == p.mine && q.clock > p.mine;
    invariant later_sent: forall (p: Proc, e: eAck) :: requesting(p) && inflight e && e targets p ==>
        after(e.from, e.ver, p);
    invariant later: forall (p: Proc, q: Proc) :: requesting(p) && q != p && q in p.acked ==>
        q in p.told && after(q, p.told[q].ver, p);
}
// A process in its critical section is ahead of all, as it knows them: those it learns of later come later
Theorem Ahead {
    invariant ahead: forall (p: Proc, q: Proc) :: p is Critical && q != p ==> beats(p, q);
}
Theorem Mutex {
    invariant mutex: forall (p: Proc, q: Proc) :: p is Critical && q is Critical ==> p == q;
}

// LamportMutex_proofs.tla: THEOREM Safety (Spec => []Mutex), for any number of processes and clocks. TypeCorrect is
// P's typing; BasicInvariant and ClockInvariant are one_at_a_time and Acks.
Proof LamportMutex_proofs_proof {
    prove setup;
    prove routing, requests using setup;
    prove one_at_a_time using setup, routing, requests;
    prove Acks using setup, routing, requests, one_at_a_time;
    prove Ahead using setup, routing, requests, one_at_a_time, Acks;
    prove Mutex using setup, requests, one_at_a_time, Acks, Ahead;
}

// MCLamportMutex.cfg: INVARIANTS TypeOK BoundedNetwork Mutex, for N = 3 and clocks up to 6; here any. BoundedNetwork
// is req_one and ack_one: a request and an ack on a channel at most; releases are bounded only by FIFO order.
Proof MCLamportMutex_cfg {
    prove setup;
    prove routing, requests using setup;
    prove one_at_a_time using setup, routing, requests;
    prove Acks using setup, routing, requests, one_at_a_time;
    prove Ahead using setup, routing, requests, one_at_a_time, Acks;
    prove Mutex using setup, requests, one_at_a_time, Acks, Ahead;
}

// APLamportMutex.cfg (Apalache): INVARIANT Mutex, for N = 3; here any number
Proof APLamportMutex_cfg {
    prove setup;
    prove routing, requests using setup;
    prove one_at_a_time using setup, routing, requests;
    prove Acks using setup, routing, requests, one_at_a_time;
    prove Ahead using setup, routing, requests, one_at_a_time, Acks;
    prove Mutex using setup, requests, one_at_a_time, Acks, Ahead;
}
