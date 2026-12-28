// GermanData.tla (German's cache-coherence protocol, with data) as P: a Home directory and Cache machines. A cache
// asks for a shared or an exclusive copy; the home serves one request at a time: it invalidates the sharers it must
// (all for an exclusive copy, the exclusive holder for a shared one), each answering with an InvAck that carries
// back an exclusive copy's data, then grants. TLA's three channels a node are messages; where TLA reads a channel
// slot, the home knows it from the cache's answers: a cache acks a grant (eGntAck), and an InvAck frees its Inv's
// slot. P differs: so a message isn't sent into a full slot, the home invalidates a cache only once its last grant
// or Inv is answered, and a cache asks again only once granted, where TLA lets it ask once its last request is taken.
// Cache states are machine states; NoData is -1. auxData, the last value stored, is the Latest spec's.

event eReq: (c: Cache, excl: bool);
event eInv;
event eGnt: (excl: bool, val: int);
event eGntAck: (c: Cache);
event eInvAck: (c: Cache, val: int);
event eStep; // a machine's next spontaneous action
event eInit: (val: int);
event eStore: (val: int);
event eCopy: (c: Cache, excl: bool, val: int); // c got a copy
event eDrop: (c: Cache);                         // c gave its copy up

pure ndata(): int; // data values are 0..ndata()-1
pure home(): Home;
init-condition 1 <= ndata() && ndata() <= 100;
init-condition home() is Home && forall (h: Home) :: h == home();

machine Home {
    var shrSet: set[Cache];
    var invSet: set[Cache];
    var exGntd: bool;
    var cur: Cache;          // curPtr: whose request is being served; null is NoNode
    var excl: bool;          // curCmd: ReqE if true, else ReqS
    var memData: int;
    var busy: set[Cache];    // caches with a grant or an Inv not yet answered: chan2 isn't empty

    start state Start {
        defer eReq;
        entry {
            shrSet = default(set[Cache]);
            invSet = default(set[Cache]);
            exGntd = false;
            cur = default(Cache);
            excl = false;
            memData = choose(ndata());
            busy = default(set[Cache]);
            announce eInit, (val = memData,);
            goto Idle;
        }
    }
    state Idle { // curCmd = "Empty"; every Inv is answered
        on eReq do (m: (c: Cache, excl: bool)) { // RecvReq
            cur = m.c;
            excl = m.excl;
            invSet = shrSet;
            send this, eStep;
            goto Serving;
        }
        on eGntAck do (m: (c: Cache)) {
            busy -= (m.c);
        }
    }
    state Serving {
        defer eReq;
        on eGntAck do (m: (c: Cache)) {
            busy -= (m.c);
        }
        on eInvAck do (m: (c: Cache, val: int)) { // RecvInvAck
            busy -= (m.c);
            shrSet -= (m.c);
            if (exGntd) {
                exGntd = false;
                memData = m.val;
            }
        }
        on eStep do {
            var i: Cache;
            if (invSet != default(set[Cache]) && (excl || exGntd) && $) { // SendInv
                i = choose(invSet);
                if (!(i in busy)) {
                    send i, eInv;
                    invSet -= (i);
                    busy += (i);
                }
                send this, eStep;
            } else if (!exGntd && (!excl || shrSet == default(set[Cache])) && !(cur in busy)) { // SendGnt
                send cur, eGnt, (excl = excl, val = memData);
                shrSet += (cur);
                busy += (cur);
                exGntd = excl;
                cur = default(Cache);
                goto Idle;
            } else {
                send this, eStep;
            }
        }
    }
}

machine Cache {
    var val: int;
    var asked: bool; // a request of its own is on the way or being served

    start state Start {
        entry {
            val = -1;
            asked = false;
            send this, eStep;
            goto Invalid;
        }
    }
    state Invalid {
        on eStep do {
            if (!asked && $) { // SendReq
                asked = true;
                send home(), eReq, (c = this, excl = $);
            }
            send this, eStep;
        }
        on eGnt do (m: (excl: bool, val: int)) {
            Granted(m.excl, m.val);
        }
    }
    state Shared { // an exclusive request is granted only once its own copy is invalidated
        on eStep do {
            if (!asked && $) { // SendReq
                asked = true;
                send home(), eReq, (c = this, excl = true);
            }
            send this, eStep;
        }
        on eInv do {
            Ack();
        }
    }
    state Exclusive {
        on eStep do {
            if ($) { // Store
                val = choose(ndata());
                announce eStore, (val = val,);
            }
            send this, eStep;
        }
        on eInv do {
            announce eDrop, (c = this,);
            send home(), eInvAck, (c = this, val = val);
            val = -1;
            goto Invalid;
        }
    }

    fun Ack() { // SendInvAck, from a shared copy
        announce eDrop, (c = this,);
        send home(), eInvAck, (c = this, val = -1);
        val = -1;
        goto Invalid;
    }
    fun Granted(ex: bool, d: int) { // RecvGnt
        announce eCopy, (c = this, excl = ex, val = d);
        val = d;
        asked = false;
        send home(), eGntAck, (c = this,);
        if (ex) {
            goto Exclusive;
        }
        goto Shared;
    }
}

// auxData: the value last stored
spec Latest observes eInit, eStore {
    var aux: int;
    start state Watching {
        on eInit do (m: (val: int)) {
            aux = m.val;
        }
        on eStore do (m: (val: int)) {
            aux = m.val;
        }
    }
}

Lemma setup {
    invariant one_home: home() is Home && forall (h: Home) :: h == home();
    invariant sizes: 1 <= ndata() && ndata() <= 100;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Home || m is Cache;
    invariant req_to: forall (e: eReq, m: machine) :: sent e && e targets m ==> m is Home;
    invariant gntack_to: forall (e: eGntAck, m: machine) :: sent e && e targets m ==> m is Home;
    invariant invack_to: forall (e: eInvAck, m: machine) :: sent e && e targets m ==> m is Home;
    invariant inv_to: forall (e: eInv, m: machine) :: sent e && e targets m ==> m is Cache;
    invariant gnt_to: forall (e: eGnt, m: machine) :: sent e && e targets m ==> m is Cache;
}
// Before the home starts, caches have at most asked
Lemma boot {
    invariant caches: forall (c: Cache) :: home() is Start ==> c is Start || c is Invalid;
    invariant no_inv: forall (e: eInv) :: home() is Start ==> !inflight e;
    invariant no_gnt: forall (e: eGnt) :: home() is Start ==> !inflight e;
    invariant no_gntack: forall (e: eGntAck) :: home() is Start ==> !inflight e;
    invariant no_invack: forall (e: eInvAck) :: home() is Start ==> !inflight e;
}
// The steps: one spontaneous step a machine at a time
Lemma steps {
    invariant step_home: forall (e: eStep, h: Home) :: inflight e && e targets h ==> h is Serving;
    invariant step_cache: forall (e: eStep, c: Cache) :: inflight e && e targets c ==> !(c is Start);
    invariant step_one: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
}
// A cache's slot: at most one message between it and the home that the home waits on, and the home knows of it
Lemma slots {
    invariant inv_busy: forall (e: eInv, c: Cache) :: inflight e && e targets c ==> c in home().busy &&
        c in home().shrSet;
    invariant gnt_busy: forall (e: eGnt, c: Cache) :: inflight e && e targets c ==> c in home().busy &&
        c in home().shrSet && c.asked && !(c is Exclusive) && !(c is Start);
    invariant gntack_busy: forall (e: eGntAck) :: inflight e ==> e.c in home().busy && e.c in home().shrSet;
    invariant invack_busy: forall (e: eInvAck) :: inflight e ==> e.c in home().busy && e.c in home().shrSet &&
        e.c is Invalid;
    invariant inv_one: forall (e: eInv, f: eInv, c: Cache) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant gnt_one: forall (e: eGnt, f: eGnt, c: Cache) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant gntack_one: forall (e: eGntAck, f: eGntAck) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant invack_one: forall (e: eInvAck, f: eInvAck) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant inv_gnt: forall (e: eInv, f: eGnt, c: Cache) :: inflight e && inflight f && e targets c ==>
        !(f targets c);
    invariant inv_gntack: forall (e: eInv, f: eGntAck) :: inflight e && inflight f ==> !(e targets f.c);
    invariant inv_invack: forall (e: eInv, f: eInvAck) :: inflight e && inflight f ==> !(e targets f.c);
    invariant gnt_gntack: forall (e: eGnt, f: eGntAck) :: inflight e && inflight f ==> !(e targets f.c);
    invariant gnt_invack: forall (e: eGnt, f: eInvAck) :: inflight e && inflight f ==> !(e targets f.c);
    invariant gntack_invack: forall (e: eGntAck, f: eInvAck) :: inflight e && inflight f ==> e.c != f.c;
}
// Requests: a cache has one at a time, on the way, being served, or granted
Lemma requests {
    invariant req_asked: forall (e: eReq) :: inflight e ==> e.c.asked && (e.c is Invalid || e.c is Shared) &&
        (!e.excl ==> e.c is Invalid);
    invariant req_one: forall (e: eReq, f: eReq) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant serving: forall (h: Home) :: h is Serving ==> h.cur.asked && (h.cur is Invalid || h.cur is Shared) &&
        (!h.excl ==> h.cur is Invalid);
    invariant req_served: forall (e: eReq, h: Home) :: inflight e && h is Serving ==> e.c != h.cur;
    invariant req_gnt: forall (e: eReq, f: eGnt) :: inflight e && inflight f ==> !(f targets e.c);
    invariant serving_gnt: forall (h: Home, f: eGnt) :: inflight f && h is Serving ==> !(f targets h.cur);
    invariant cur_cache: forall (h: Home) :: h is Serving ==> h.cur != default(Cache);
    invariant exclusive_done: forall (c: Cache) :: c is Exclusive ==> !c.asked;
    invariant invalid_set: forall (h: Home, c: Cache) :: h is Serving && c in h.invSet ==> c in h.shrSet;
    invariant caches_only: forall (h: Home) :: !(h is Start) ==> !(default(Cache) in h.shrSet) &&
        !(default(Cache) in h.invSet) && !(default(Cache) in h.busy);
}
// The directory: a cache with a copy, or one on the way, is a sharer; an exclusive grant has one sharer, which holds
// the copy, is being granted it, or is giving it back
Lemma directory {
    invariant accurate: forall (c: Cache) :: !(home() is Start) && (c is Shared || c is Exclusive) ==>
        c in home().shrSet;
    invariant exclusive: forall (c: Cache) :: c is Exclusive ==> home().exGntd;
    invariant gnt_excl: forall (e: eGnt) :: inflight e && e.excl ==> home().exGntd;
    invariant gnt_shared: forall (e: eGnt) :: inflight e && !e.excl ==> !home().exGntd;
    invariant one_sharer: forall (c: Cache, d: Cache) :: !(home() is Start) && home().exGntd &&
        c in home().shrSet && d in home().shrSet ==> c == d;
    invariant owner: forall (c: Cache) :: !(home() is Start) && home().exGntd && c in home().shrSet ==>
        c is Exclusive || (exists (e: eGnt) :: inflight e && e targets c && e.excl) ||
        exists (e: eInvAck) :: inflight e && e.c == c;
    invariant owner_shares: !(home() is Start) && home().exGntd ==> home().shrSet != default(set[Cache]);
    invariant inv_owner: forall (e: eInv, c: Cache) :: inflight e && e targets c && home().exGntd ==> c is Exclusive;
    invariant inv_copy: forall (e: eInv, c: Cache) :: inflight e && e targets c ==> c is Shared || c is Exclusive;
    invariant gntack_copy: forall (e: eGntAck) :: inflight e ==> e.c is Shared || e.c is Exclusive;
    invariant sharer_copy: forall (c: Cache) :: !(home() is Start) && c in home().shrSet && !(c in home().busy) ==>
        c is Shared || c is Exclusive;
    invariant idle_inv: forall (e: eInv) :: inflight e ==> home() is Serving && (home().excl || home().exGntd);
    invariant idle_invack: forall (e: eInvAck) :: inflight e ==> home() is Serving &&
        (home().excl || home().exGntd);
    invariant fresh_inv: forall (e: eInv, c: Cache) :: inflight e && e targets c ==> !(c in home().invSet);
    invariant fresh_invack: forall (e: eInvAck) :: inflight e ==> !(e.c in home().invSet);
}
// DataProp, TransactionConsistency, WritebackCarriesLatest and ExclusiveIsolation's message part
Lemma contents {
    invariant mem: !(home() is Start) && !home().exGntd ==> home().memData == Latest.aux;
    invariant copies: forall (c: Cache) :: (c is Shared || c is Exclusive) ==> c.val == Latest.aux;
    invariant gnt_val: forall (e: eGnt) :: inflight e ==> e.val == Latest.aux;
    invariant invack_val: forall (e: eInvAck) :: inflight e && home().exGntd ==> e.val == Latest.aux;
    invariant transaction: forall (h: Home) :: !(h is Start) ==> (h is Idle) == (h.cur == default(Cache));
}
// Coherence: an exclusive copy is the only copy, a shared one has no exclusive one beside it
Theorem Coherence {
    invariant coherence: forall (i: Cache, j: Cache) :: i != j ==> (i is Exclusive ==> !(j is Shared) &&
        !(j is Exclusive)) && (i is Shared ==> !(j is Exclusive));
    invariant isolation: forall (i: Cache, j: Cache, e: eGnt, f: eInvAck) :: i is Exclusive && i != j &&
        inflight e && inflight f ==> !(e targets j) && f.c != j;
    invariant writeback: forall (f: eInvAck, j: Cache, e: eGnt, g: eInvAck) :: inflight f && home() is Serving &&
        home().exGntd && j != f.c && inflight e && inflight g ==> !(j is Exclusive) && !(e targets j && e.excl) &&
        g.c != j;
}

// MCGermanData.cfg, APGermanData.cfg: INVARIANTS TypeOK, Coherence, DataProp, TransactionConsistency,
// DirectoryAccurate, ExclusiveIsolation, WritebackCarriesLatest, for two nodes and two values; here any number.
// PROPERTY Refinement, of GermanControl, the protocol without val: by construction, as this is that program with
// data added.
Proof MCGermanData_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
Proof APGermanData_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
// MCGermanControl.cfg, APGermanControl.cfg: GermanControl, the protocol without data, INVARIANTS TypeOK and Coherence;
// PROPERTY Refinement, of GermanCMPWithMutex by the identity: a finite set of nodes never uses Other
Proof MCGermanControl_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
Proof APGermanControl_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
// MCGermanCMPWithMutex.cfg, APGermanCMPWithMutex.cfg: GermanCMPWithMutex, the CMP abstraction (two nodes and Other
// for the rest, so that a finite model covers any number), INVARIANTS TypeOK, Coherence and Lemma_1 (Coherence's
// writeback). The proof here is for any number of nodes without the abstraction.
Proof MCGermanCMPWithMutex_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
Proof APGermanCMPWithMutex_cfg {
    prove setup, boot, steps, slots, requests, directory, contents, Coherence;
}
