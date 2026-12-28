// InternalMemory.tla (CachingMemory; its copies in Composing, Liveness, RealTime) as P, with LiveInternalMemory.tla's
// fairness: a Proc machine per processor and the Memory, TLA's mem, serving one request a step. Req(p) is p's own step
// (eIssue): it picks any request of MReq and sends it; Do(p) is the Memory taking it and answering; Rsp(p) is p taking
// the answer. ctl[p] is where p's request is: rdy, p Ready; busy, its eReq on the way; done, its eRsp on the way.
// buf[p] is that request's payload, p's req while busy and its buf after. memInt is what Send and Reply say, told to
// specs as eSend and eReply. Adr and Val are sets of ints, NoVal an int outside Val. P differs: a read's val is NoVal
// (MReq's read has none); Liveness2's fairness (WF of Do or Rsp) is P's: every event sent is taken.

type tReq = (wr: bool, adr: int, val: int); // MReq: [op |-> "Rd", adr] or [op |-> "Wr", adr, val]

event eIssue;                          // p's own step: Req(p)
event eReq: (from: Proc, req: tReq);   // ctl[p] = "busy", buf[p] the request
event eRsp: (val: int);                // ctl[p] = "done", buf[p] the answer
event eSend: (p: Proc, req: tReq);     // Send(p, req, memInt, memInt'), told to specs
event eReply: (p: Proc, val: int);     // Reply(p, buf[p], memInt, memInt')

// Adr, Val and NoVal == CHOOSE v : v \notin Val
pure adrs(): set[int];
pure vals(): set[int];
pure noVal(): int;
init-condition sizeof(adrs()) > 0 && sizeof(vals()) > 0 && !(noVal() in vals());
pure memory(): Memory;
init-condition memory() is Memory && forall (m: Memory) :: m == memory();

machine Memory {
    var mem: map[int, int];
    start state Start {
        entry { // IInit: mem \in [Adr -> Val]
            var a: int;
            mem = default(map[int, int]);
            foreach (a in adrs())
                invariant forall (b: int) :: (b in mem) == (b in visited);
                invariant forall (b: int) :: b in mem ==> mem[b] in vals();
            {
                mem[a] = choose(vals());
            }
            goto Serving;
        }
    }
    state Serving {
        on eReq do (m: (from: Proc, req: tReq)) { // Do(p)
            if (m.req.wr) {
                mem[m.req.adr] = m.req.val;
                send m.from, eRsp, (val = noVal(),);
            } else {
                send m.from, eRsp, (val = mem[m.req.adr],);
            }
        }
    }
}

machine Proc {
    var req: tReq; // buf[p] while busy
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
            } else {
                req = (wr = false, adr = choose(adrs()), val = noVal());
            }
            announce eSend, (p = this, req = req);
            send memory(), eReq, (from = this, req = req);
            goto Busy;
        }
    }
    state Busy {
        on eRsp do (m: (val: int)) { // Rsp(p)
            buf = m.val;
            announce eReply, (p = this, val = buf);
            send this, eIssue;
            goto Ready;
        }
    }
}

// MReq
pure isReq(r: tReq): bool = r.adr in adrs() && (r.wr ==> r.val in vals()) && (!r.wr ==> r.val == noVal());

Lemma setup {
    invariant sizes: sizeof(adrs()) > 0 && sizeof(vals()) > 0 && !(noVal() in vals());
    invariant one_memory: memory() is Memory && forall (m: Memory) :: m == memory();
}
Lemma routing {
    invariant req_to: forall (e: eReq, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == memory());
    invariant to_proc: forall (e: event, m: machine) :: sent e && e targets m && (e is eRsp || e is eIssue) ==>
        m is Proc;
}
// ctl[p] has one value: a Ready p has its eIssue coming and nothing else; a Busy one its request or its answer
Lemma one_at_a_time {
    invariant issue: forall (e: eIssue, p: Proc) :: inflight e && e targets p ==> p is Ready;
    invariant one_issue: forall (e: eIssue, f: eIssue, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant ready: forall (p: Proc) :: p is Ready ==> exists (e: eIssue) :: inflight e && e targets p;
    invariant requested: forall (e: eReq) :: inflight e ==> e.from is Busy && e.req == e.from.req;
    invariant one_req: forall (e: eReq, f: eReq) :: inflight e && inflight f && e.from == f.from ==> e == f;
    invariant answered: forall (e: eRsp, p: Proc) :: inflight e && e targets p ==> p is Busy &&
        forall (f: eReq) :: !(inflight f && f.from == p);
    invariant one_rsp: forall (e: eRsp, f: eRsp, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant busy: forall (p: Proc) :: p is Busy ==> (exists (e: eReq) :: inflight e && e.from == p) ||
        (exists (e: eRsp) :: inflight e && e targets p);
}
// TypeInvariant /\ BufConsistent (InternalMemory_proof's Inv): mem \in [Adr -> Val]; buf[p] \in MReq while busy,
// \in Val \cup {NoVal} when done or rdy
Theorem Inv {
    invariant mem: forall (m: Memory, a: int) :: !(m is Start) ==> (a in m.mem) == (a in adrs()) &&
        (a in m.mem ==> m.mem[a] in vals());
    invariant busy_buf: forall (e: eReq) :: sent e ==> isReq(e.req);
    invariant busy_req: forall (p: Proc) :: p is Busy ==> isReq(p.req);
    invariant done_buf: forall (e: eRsp) :: sent e ==> e.val in vals() || e.val == noVal();
    invariant rdy_buf: forall (p: Proc) :: !(p is Start) ==> p.buf in vals() || p.buf == noVal();
}

// InternalMemory_proof.tla: THEOREM ISpec => []TypeInvariant, by the inductive Inv == TypeInvariant /\ BufConsistent
Proof InternalMemory_proof {
    prove setup, routing, one_at_a_time, Inv;
}
// MCInternalMemory.cfg: INVARIANT TypeInvariant, for two processors, three addresses, two values; here any
Proof MCInternalMemory_cfg {
    prove setup, routing, one_at_a_time, Inv;
}
// MCLiveInternalMemory.cfg (Liveness): LISpec's safety as above; of its PROPERTYs, PTst's spec Responds checks
// LivenessProperty (busy ~> rdy), which Liveness (WF of Do(p) and of Rsp(p)) gives, but not Liveness itself
Proof MCLiveInternalMemory_cfg {
    prove setup, routing, one_at_a_time, Inv;
}
