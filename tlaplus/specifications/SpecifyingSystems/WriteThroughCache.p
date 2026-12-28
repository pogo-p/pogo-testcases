// WriteThroughCache.tla (CachingMemory; WriteThroughCacheInstanced.tla, and LiveWriteThroughCache.tla's fairness) as P:
// a Proc machine per processor and the Bus. DoWr(p) writes every cache holding the address in one step, as a snooping
// bus does, so the caches, memQ and wmem are the Bus's, serving one request a step. Proc is ctl[p] and buf[p] as in
// InternalMemory.p: Req(p) is its eIssue step, Rsp(p) its taking the answer. The Bus serves an eRead by DoRd (a hit) or
// RdMiss (a miss: ctl[p] = "waiting" is p in waiting, and the read joins memQ), an eWrite by DoWr; MemQWr and MemQRd
// are its eDrain step, one per entry of memQ, and Evict(p, a) its eEvict step. P differs: memQ is the entries numbered
// first..next-1; an address not cached is absent, not NoVal; vmem is a variable the Bus keeps as it queues a write, not
// recomputed from memQ; MemQRd tells p (eFilled), which asks again for its DoRd; a request needing memQ while it is
// full is put back; an eviction is scheduled after a DoRd or DoWr, put back while p waits for that address. Spec ISpec
// is InternalMemory's ISpec under the refinement mapping omem = vmem, octl = ctl with "waiting" as "busy", obuf = buf.

type tReq = (wr: bool, adr: int, val: int); // MReq: [op |-> "Rd", adr] or [op |-> "Wr", adr, val]
type tEntry = (p: Proc, req: tReq);         // memQ's Proc \X MReq

event eIssue;                               // p's own step: Req(p)
event eRead: (from: Proc, req: tReq);       // to the Bus
event eWrite: (from: Proc, req: tReq);
event eRsp: (val: int);                     // DoRd's or DoWr's answer: ctl[p] = "done"
event eFilled;                              // MemQRd put p's read into its cache
event eDrain;                               // the Bus's own step: MemQWr or MemQRd
event eEvict: (p: Proc, a: int);            // the Bus's own step: Evict(p, a)
event eSend: (p: Proc, req: tReq);          // Send(p, req, memInt, memInt'), told to specs
event eReply: (p: Proc, val: int);          // Reply(p, buf[p], memInt, memInt')
event eDo: (p: Proc, req: tReq, val: int);  // Do(p) of ISpec, with buf[p]' (NoVal for a write)

// Adr, Val, NoVal == CHOOSE v : v \notin Val, and QLen
pure adrs(): set[int];
pure vals(): set[int];
pure noVal(): int;
pure qlen(): int;
init-condition sizeof(adrs()) > 0 && sizeof(vals()) > 0 && !(noVal() in vals()) && qlen() > 0;
pure bus(): Bus;
init-condition bus() is Bus && forall (b: Bus) :: b == bus();

// MReq
pure isReq(r: tReq): bool = r.adr in adrs() && (r.wr ==> r.val in vals()) && (!r.wr ==> r.val == noVal());

machine Bus {
    var wmem: map[int, int];
    var vmem: map[int, int];                     // wmem with memQ's writes done
    var memQ: map[int, tEntry];                  // numbered first..next-1
    var first: int;
    var next: int;
    var cache: map[Proc, map[int, int]];         // cache[p][a], absent for NoVal
    var waiting: map[Proc, (n: int, adr: int)];  // ctl[p] = "waiting": its read's number in memQ, buf[p].adr
    start state Start {
        entry { // Init: wmem \in [Adr -> Val], every cache empty, memQ = << >>
            var a: int;
            wmem = default(map[int, int]);
            foreach (a in adrs())
                invariant forall (b: int) :: (b in wmem) == (b in visited);
                invariant forall (b: int) :: b in wmem ==> wmem[b] in vals();
            {
                wmem[a] = choose(vals());
            }
            vmem = wmem;
            memQ = default(map[int, tEntry]);
            first = 0;
            next = 0;
            cache = default(map[Proc, map[int, int]]);
            waiting = default(map[Proc, (n: int, adr: int)]);
            goto Serving;
        }
    }
    state Serving {
        on eRead do (m: (from: Proc, req: tReq)) {
            if (Cached(m.from, m.req.adr)) {
                DoRd(m.from, m.req);
            } else if (next - first >= qlen()) {
                send this, eRead, m; // Len(memQ) < QLen fails: later
            } else { // RdMiss(p)
                waiting[m.from] = (n = next, adr = m.req.adr);
                Enqueue(m.from, m.req);
            }
        }
        on eWrite do (m: (from: Proc, req: tReq)) {
            if (next - first >= qlen()) {
                send this, eWrite, m; // Len(memQ) < QLen fails: later
            } else {
                DoWr(m.from, m.req);
            }
        }
        on eDrain do {
            var e: tEntry;
            if (first == next) {
                return;
            }
            e = memQ[first];
            memQ -= (first);
            first = first + 1;
            if (e.req.wr) { // MemQWr
                wmem[e.req.adr] = e.req.val;
            } else { // MemQRd
                Fill(e.p, e.req.adr, vmem[e.req.adr]);
                send e.p, eFilled;
            }
        }
        on eEvict do (m: (p: Proc, a: int)) { // Evict(p, a)
            if (m.p in waiting && waiting[m.p].adr == m.a) {
                send this, eEvict, m;
            } else if (m.p in cache) {
                cache[m.p] -= (m.a);
            }
        }
    }

    fun Cached(p: Proc, a: int): bool {
        return p in cache && a in cache[p];
    }
    fun Fill(p: Proc, a: int, v: int) {
        if (!(p in cache)) {
            cache[p] = default(map[int, int]);
        }
        cache[p][a] = v;
    }
    fun Enqueue(p: Proc, r: tReq) {
        memQ[next] = (p = p, req = r);
        next = next + 1;
        send this, eDrain;
    }
    fun DoRd(p: Proc, r: tReq) {
        var v: int;
        v = cache[p][r.adr];
        if (p in waiting) {
            waiting -= (p);
        }
        announce eDo, (p = p, req = r, val = v);
        send p, eRsp, (val = v,);
        if ($) {
            send this, eEvict, (p = p, a = r.adr);
        }
    }
    fun DoWr(p: Proc, r: tReq) {
        var q: Proc;
        var c: map[Proc, map[int, int]];
        c = cache;
        foreach (q in c)
            invariant forall (x: Proc) :: (x in cache) == (x in c) && (x in c) == (x in old(cache));
            invariant (default(Proc) in cache) == (default(Proc) in old(cache));
            invariant forall (x: Proc, b: int) :: x in cache ==> (b in cache[x]) == (b in old(cache)[x]);
            invariant forall (x: Proc, b: int) :: x in cache && b in cache[x] && (b != r.adr || !(x in visited)) ==>
                cache[x][b] == old(cache)[x][b];
            invariant forall (x: Proc) :: x in visited && x in cache && r.adr in cache[x] ==> cache[x][r.adr] == r.val;
        {
            if (r.adr in cache[q]) {
                cache[q][r.adr] = r.val;
            }
        }
        Fill(p, r.adr, r.val);
        vmem[r.adr] = r.val;
        announce eDo, (p = p, req = r, val = noVal());
        send p, eRsp, (val = noVal(),);
        Enqueue(p, r);
        if ($) {
            send this, eEvict, (p = p, a = r.adr);
        }
    }
}

machine Proc {
    var req: tReq; // buf[p] while busy or waiting
    var buf: int;  // buf[p] otherwise: the last answer, NoVal at first
    start state Start {
        entry {
            req = default(tReq);
            buf = noVal();
            send this, eIssue;
            goto Ready;
        }
    }
    state Ready {
        on eIssue do { // Req(p)
            if ($) {
                req = (wr = true, adr = choose(adrs()), val = choose(vals()));
                announce eSend, (p = this, req = req);
                send bus(), eWrite, (from = this, req = req);
            } else {
                req = (wr = false, adr = choose(adrs()), val = noVal());
                announce eSend, (p = this, req = req);
                send bus(), eRead, (from = this, req = req);
            }
            goto Busy;
        }
    }
    state Busy {
        on eFilled do { // waiting: ask again for DoRd(p)
            send bus(), eRead, (from = this, req = req);
        }
        on eRsp do (m: (val: int)) { // Rsp(p)
            buf = m.val;
            announce eReply, (p = this, val = buf);
            send this, eIssue;
            goto Ready;
        }
    }
}

// InternalMemory's ISpec on omem, octl, obuf: each step one of Req(p), Do(p), Rsp(p). omem is learnt as reads show it
// (IInit's mem is any), busy and done are octl[p] = "busy" and "done", with obuf[p]
spec ISpec observes eSend, eDo, eReply {
    var omem: map[int, int];
    var busy: map[Proc, tReq];
    var done: map[Proc, int];
    start state Watching {
        on eSend do (m: (p: Proc, req: tReq)) { // Req(p)
            assert !(m.p in busy) && !(m.p in done), "Req(p) while ctl[p] # rdy";
            assert isReq(m.req), "a request not in MReq";
            busy[m.p] = m.req;
        }
        on eDo do (m: (p: Proc, req: tReq, val: int)) { // Do(p)
            assert m.p in busy && busy[m.p] == m.req, "Do(p) of no request";
            if (m.req.wr) {
                assert m.val == noVal(), "a write's buf not NoVal";
                omem[m.req.adr] = m.req.val;
            } else if (m.req.adr in omem) {
                assert m.val == omem[m.req.adr], "a read not of mem";
            } else {
                assert m.val in vals(), "a read not in Val";
                omem[m.req.adr] = m.val;
            }
            busy -= (m.p);
            done[m.p] = m.val;
        }
        on eReply do (m: (p: Proc, val: int)) { // Rsp(p)
            assert m.p in done && done[m.p] == m.val, "Rsp(p) of no answer";
            done -= (m.p);
        }
    }
}
init-condition ISpec.omem == default(map[int, int]) && ISpec.busy == default(map[Proc, tReq]) &&
    ISpec.done == default(map[Proc, int]);

// where processor p's request is
pure inQ(b: Bus, n: int): bool = !(b is Start) && b.first <= n && n < b.next;
pure held(b: Bus, p: Proc, a: int): bool = !(b is Start) && p in b.cache && a in b.cache[p];
pure cached(p: Proc, a: int): bool = held(bus(), p, a);
pure waits(p: Proc): bool = !(bus() is Start) && p in bus().waiting;
pure queued(p: Proc): bool = waits(p) && bus().waiting[p].n >= bus().first;
pure rspIn(p: Proc): bool = exists (e: eRsp) :: inflight e && e targets p;
pure filledIn(p: Proc): bool = exists (e: eFilled) :: inflight e && e targets p;
pure reqIn(p: Proc): bool = (exists (e: eRead) :: inflight e && e.from == p) ||
    (exists (e: eWrite) :: inflight e && e.from == p);

Lemma setup {
    invariant sizes: sizeof(adrs()) > 0 && sizeof(vals()) > 0 && !(noVal() in vals()) && qlen() > 0;
    invariant one_bus: bus() is Bus && forall (b: Bus) :: b == bus();
}
Lemma routing {
    invariant read_to: forall (e: eRead, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == bus());
    invariant write_to: forall (e: eWrite, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == bus());
    invariant evict_to: forall (e: eEvict, m: machine) :: sent e ==> e.p is Proc && (e targets m ==> m == bus());
    invariant drain_to: forall (e: eDrain, m: machine) :: sent e && e targets m ==> m == bus();
    invariant to_proc: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eRsp || e is eIssue || e is eFilled) ==> m is Proc;
    invariant entries: forall (b: Bus, n: int) :: inQ(b, n) ==> n in b.memQ && b.memQ[n].p is Proc;
    invariant no_null: forall (b: Bus) :: !(b is Start) ==> !(default(Proc) in b.cache);
    invariant bounds: forall (b: Bus) :: !(b is Start) ==> 0 <= b.first && b.first <= b.next &&
        b.next - b.first <= qlen();
}
// ctl[p] has one value: rdy (Ready), busy (its eRead or eWrite on the way, waiting too if asking again), waiting (its
// read in memQ, or filled with eFilled on the way), done (its eRsp on the way)
Lemma one_at_a_time {
    invariant issue: forall (e: eIssue, p: Proc) :: inflight e && e targets p ==> p is Ready;
    invariant one_issue: forall (e: eIssue, f: eIssue, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant idle: forall (p: Proc) :: (p is Start || p is Ready) ==> !reqIn(p) && !rspIn(p) && !filledIn(p) &&
        !waits(p);
    invariant reading: forall (e: eRead) :: inflight e ==> e.from is Busy && e.req == e.from.req && !e.req.wr &&
        !rspIn(e.from) && !filledIn(e.from) && !queued(e.from);
    invariant writing: forall (e: eWrite) :: inflight e ==> e.from is Busy && e.req == e.from.req && e.req.wr &&
        !rspIn(e.from) && !filledIn(e.from) && !waits(e.from);
    invariant one_read: forall (e: eRead, f: eRead) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant one_write: forall (e: eWrite, f: eWrite) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant read_or_write: forall (e: eRead, f: eWrite) :: !(inflight e && inflight f && e.from == f.from);
    invariant answered: forall (e: eRsp, p: Proc) :: inflight e && e targets p ==> p is Busy && !waits(p) &&
        !filledIn(p);
    invariant one_rsp: forall (e: eRsp, f: eRsp, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant filled: forall (e: eFilled, p: Proc) :: inflight e && e targets p ==> waits(p) && !queued(p);
    invariant one_filled: forall (e: eFilled, f: eFilled, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant waiting: forall (p: Proc) :: waits(p) ==> p is Busy && !p.req.wr &&
        bus().waiting[p].adr == p.req.adr && bus().waiting[p].n < bus().next;
    invariant waiting_queued: forall (p: Proc) :: queued(p) ==> bus().memQ[bus().waiting[p].n] == (p = p, req = p.req);
    invariant waiting_filled: forall (p: Proc) :: waits(p) && !queued(p) ==> cached(p, p.req.adr);
    invariant queued_read: forall (n: int) :: inQ(bus(), n) && !bus().memQ[n].req.wr ==>
        waits(bus().memQ[n].p) && bus().waiting[bus().memQ[n].p].n == n;
}
// TypeInvariant, and Coherence strengthened: a cached value is vmem's, which is wmem's but for memQ's writes
Theorem Inv {
    invariant wmem: forall (b: Bus, a: int) :: !(b is Start) ==> (a in b.wmem) == (a in adrs()) &&
        (a in b.wmem ==> b.wmem[a] in vals());
    invariant vmem: forall (b: Bus, a: int) :: !(b is Start) ==> (a in b.vmem) == (a in adrs()) &&
        (a in b.vmem ==> b.vmem[a] in vals());
    invariant memq: forall (b: Bus, n: int) :: inQ(b, n) ==> isReq(b.memQ[n].req);
    invariant read_buf: forall (e: eRead) :: sent e ==> isReq(e.req);
    invariant write_buf: forall (e: eWrite) :: sent e ==> isReq(e.req);
    invariant busy_req: forall (p: Proc) :: p is Busy ==> isReq(p.req);
    invariant rsp_buf: forall (e: eRsp) :: sent e ==> e.val in vals() || e.val == noVal();
    invariant rdy_buf: forall (p: Proc) :: !(p is Start) ==> p.buf in vals() || p.buf == noVal();
    invariant cache_vmem: forall (b: Bus, p: Proc, a: int) :: held(b, p, a) ==> a in adrs() &&
        b.cache[p][a] == b.vmem[a];
    invariant coherence: forall (b: Bus, p: Proc, q: Proc, a: int) :: held(b, p, a) && held(b, q, a) ==>
        b.cache[p][a] == b.cache[q][a];
}
// vmem is wmem with memQ's writes done: an address memQ doesn't write holds wmem's value, else its last write's
Theorem Vmem {
    invariant unwritten: forall (b: Bus, a: int) :: !(b is Start) && (forall (n: int) :: inQ(b, n) ==>
        !(b.memQ[n].req.wr && b.memQ[n].req.adr == a)) ==> b.vmem[a] == b.wmem[a];
    invariant last_write: forall (b: Bus, n: int) :: inQ(b, n) && b.memQ[n].req.wr && (forall (k: int) ::
        inQ(b, k) && k > n ==> !(b.memQ[k].req.wr && b.memQ[k].req.adr == b.memQ[n].req.adr)) ==>
        b.vmem[b.memQ[n].req.adr] == b.memQ[n].req.val;
}
// The refinement mapping: omem = vmem where reads or writes showed it; octl and obuf as ctl and buf
Theorem Refinement {
    invariant omem: forall (a: int) :: a in ISpec.omem ==> !(bus() is Start) && ISpec.omem[a] == bus().vmem[a];
    invariant rdy: forall (p: Proc) :: (p is Start || p is Ready) ==> !(p in ISpec.busy) && !(p in ISpec.done);
    invariant busy: forall (p: Proc) :: p is Busy && !rspIn(p) ==> p in ISpec.busy && ISpec.busy[p] == p.req &&
        !(p in ISpec.done);
    invariant done: forall (e: eRsp, p: Proc) :: inflight e && e targets p ==> p in ISpec.done &&
        ISpec.done[p] == e.val && !(p in ISpec.busy);
}

// MCWriteThroughCache.cfg: INVARIANTS TypeInvariant Coherence LM_Inner_TypeInvariant, PROPERTY LM_Inner_ISpec (the
// refinement), for two processors, one address, two values, QLen = 1; here any
Proof MCWriteThroughCache_cfg {
    prove setup, routing, one_at_a_time, Inv, Vmem, Refinement;
}
// MCLiveWriteThroughCache.cfg (Liveness): LSpec => LM_Inner_LISpec, its safety as above; LM_Inner_Liveness (each busy
// processor's Do and Rsp happen) is PTst's spec Responds
Proof MCLiveWriteThroughCache_cfg {
    prove setup, routing, one_at_a_time, Inv, Vmem, Refinement;
}
