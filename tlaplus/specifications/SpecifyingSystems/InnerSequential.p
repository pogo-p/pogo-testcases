// InnerSequential.tla (AdvancedExamples, on RegisterInterface.tla) as P: sequential consistency, a Proc machine per
// processor (regFile[p]), a Port per processor (opQ[p]) and the Mem (mem). IssueRequest(p, req, reg) is the Proc's
// eIssue step, one per free register: it puts any request there and sends it to its Port; RespondToRd and RespondToWr
// are the Port's eRespond step, answering with any value for a read; RemoveOp(p) is the Port's eRemove step, sending
// the head op, once answered, to the Mem, which does a write and takes a read only if mem holds its value (Internal):
// the Port drops the op when the Mem took it, else tries again. P differs: opQ[p] is ops numbered first..next-1 and
// slot[reg] the number of reg's op not yet answered, which TLA finds by CHOOSE; a reg of Done is done = true;
// regFile[p] changes when the Proc takes the Port's answer, so a busy register's op may be on its way or answered.
// Spec Serial states what the spec is for: the ops the Mem takes, in its order, are a serial history.

enum tOp { Free, Rd, Wr }
type tReg = (op: tOp, adr: int, val: int);           // RegValue
type tEntry = (req: tReg, reg: int, done: bool);     // opQ[p][i]: done is reg = Done

event eIssue: (reg: int);                       // p's own step: IssueRequest(p, _, reg)
event eOp: (reg: int, req: tReg);               // to p's Port: opQ[p]'s new op
event eRespond: (reg: int);                     // the Port's own step: RespondToRd or RespondToWr
event eAnswer: (reg: int, val: int);            // to p: regFile[p][reg] is Free, with val for a read
event eRemove;                                  // the Port's own step: RemoveOp
event eApply: (from: Port, req: tReg);          // to the Mem: opQ[p]'s head
event eApplied: (ok: bool);                     // Internal(p) happened, or its guard failed
event eIssued: (p: Proc, reg: int);             // told to specs
event eFreed: (p: Proc, reg: int);
event eTaken: (req: tReg);                      // the Mem took an op: Internal(p)

// Reg, Adr, Val
pure regs(): set[int];
pure adrs(): set[int];
pure vals(): set[int];
init-condition sizeof(regs()) > 0 && sizeof(adrs()) > 0 && sizeof(vals()) > 0;
pure mem(): Mem;
init-condition mem() is Mem && forall (m: Mem) :: m == mem();
// p's Port, and a Port's processor
pure port(p: Proc): Port;
pure owner(t: Port): Proc;
init-condition forall (p: Proc) :: port(p) is Port && owner(port(p)) == p;
init-condition forall (t: Port) :: owner(t) is Proc && port(owner(t)) == t;

machine Proc {
    var regFile: map[int, tReg];
    start state Start {
        entry { // Init: regFile[p] \in [Reg -> FreeRegValue]
            var r: int;
            regFile = default(map[int, tReg]);
            foreach (r in regs())
                invariant forall (s: int) :: (s in regFile) == (s in visited);
                invariant forall (s: int) :: s in regFile ==> regFile[s].op == Free &&
                    regFile[s].adr in adrs() && regFile[s].val in vals();
                invariant forall new (e: event) :: e is eIssue;
                invariant forall new (e: eIssue) :: e targets this && e.reg in visited;
                invariant forall (s: int) :: s in visited ==> exists new (e: eIssue) :: e.reg == s;
                invariant forall new (e: eIssue) :: forall new (f: eIssue) :: e.reg == f.reg ==> e == f;
            {
                regFile[r] = (op = Free, adr = choose(adrs()), val = choose(vals()));
                send this, eIssue, (reg = r,);
            }
            goto Running;
        }
    }
    state Running {
        on eIssue do (m: (reg: int)) { // IssueRequest(p, req, reg)
            if ($) {
                Issue(m.reg, (op = Wr, adr = choose(adrs()), val = choose(vals())));
            } else {
                Issue(m.reg, (op = Rd, adr = choose(adrs()), val = choose(vals())));
            }
        }
        on eAnswer do (m: (reg: int, val: int)) { // the register is Free: issue again
            regFile[m.reg] = (op = Free, adr = regFile[m.reg].adr, val = m.val);
            announce eFreed, (p = this, reg = m.reg);
            send this, eIssue, (reg = m.reg,);
        }
    }
    fun Issue(reg: int, req: tReg) {
        regFile[reg] = req;
        announce eIssued, (p = this, reg = reg);
        send port(this), eOp, (reg = reg, req = req);
    }
}

machine Port {
    var ops: map[int, tEntry];
    var first: int;
    var next: int;
    var slot: map[int, int];
    start state Start {
        entry { // opQ[p] = << >>
            ops = default(map[int, tEntry]);
            first = 0;
            next = 0;
            slot = default(map[int, int]);
            goto Serving;
        }
    }
    state Serving {
        on eOp do (m: (reg: int, req: tReg)) { Append(m.reg, m.req); }
        on eRespond do (m: (reg: int)) { Respond(m.reg); }
        on eRemove do { // RemoveOp(p), if the head is done
            if (first < next && ops[first].done) {
                send mem(), eApply, (from = this, req = ops[first].req);
                goto Removing;
            }
        }
    }
    state Removing { // the head is with the Mem
        defer eRemove;
        on eOp do (m: (reg: int, req: tReg)) { Append(m.reg, m.req); }
        on eRespond do (m: (reg: int)) { Respond(m.reg); }
        on eApplied do (m: (ok: bool)) {
            if (m.ok) {
                ops -= (first);
                first = first + 1;
                if (first < next && ops[first].done) { // its eRemove came while the old head was there
                    send this, eRemove;
                }
            } else {
                send this, eRemove;
            }
            goto Serving;
        }
    }

    fun Append(reg: int, req: tReg) {
        ops[next] = (req = req, reg = reg, done = false);
        slot[reg] = next;
        next = next + 1;
        send this, eRespond, (reg = reg,);
    }
    fun Respond(reg: int) { // RespondToRd: any value; RespondToWr
        var n: int;
        var e: tEntry;
        n = slot[reg];
        e = ops[n];
        slot -= (reg);
        if (e.req.op == Rd) {
            e.req.val = choose(vals());
        }
        e.done = true;
        ops[n] = e;
        send owner(this), eAnswer, (reg = reg, val = e.req.val);
        send this, eRemove;
    }
}

machine Mem {
    var mem: map[int, int];
    start state Start {
        entry { // Init: mem \in [Adr -> Val]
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
        on eApply do (m: (from: Port, req: tReg)) { // Internal(p): a read must find its value
            if (m.req.op == Wr) {
                mem[m.req.adr] = m.req.val;
                announce eTaken, (req = m.req,);
                send m.from, eApplied, (ok = true,);
            } else if (mem[m.req.adr] == m.req.val) {
                announce eTaken, (req = m.req,);
                send m.from, eApplied, (ok = true,);
            } else {
                send m.from, eApplied, (ok = false,);
            }
        }
    }
}

// What sequential consistency is for: the ops in the order the Mem takes them are a serial history, each read of the
// value last written there (mem is learnt as reads show it, Init's being any)
spec Serial observes eTaken {
    var mem: map[int, int];
    start state Watching {
        on eTaken do (m: (req: tReg)) {
            if (m.req.op == Wr) {
                mem[m.req.adr] = m.req.val;
            } else if (m.req.adr in mem) {
                assert m.req.val == mem[m.req.adr], "a read not of the last write";
            } else {
                mem[m.req.adr] = m.req.val;
            }
        }
    }
}
init-condition Serial.mem == default(map[int, int]);

// Request and RegValue
pure isReq(r: tReg): bool = r.op != Free && r.adr in adrs() && r.val in vals();
pure isRegVal(r: tReg): bool = r.adr in adrs() && r.val in vals();
pure inQ(t: Port, n: int): bool = !(t is Start) && t.first <= n && n < t.next;
// regFile[p][reg] is busy: its op on the way to the Port, in opQ[p] not done, or its answer on the way
pure opIn(p: Proc, r: int): bool = exists (e: eOp) :: inflight e && e targets port(p) && e.reg == r;
pure slotted(p: Proc, r: int): bool = !(port(p) is Start) && r in port(p).slot;
pure answerIn(p: Proc, r: int): bool = exists (e: eAnswer) :: inflight e && e targets p && e.reg == r;
pure issueIn(p: Proc, r: int): bool = exists (e: eIssue) :: inflight e && e targets p && e.reg == r;

Lemma setup {
    invariant sizes: sizeof(regs()) > 0 && sizeof(adrs()) > 0 && sizeof(vals()) > 0;
    invariant one_mem: mem() is Mem && forall (m: Mem) :: m == mem();
    invariant ports: forall (p: Proc) :: port(p) is Port && owner(port(p)) == p;
    invariant owners: forall (t: Port) :: owner(t) is Proc && port(owner(t)) == t;
}
Lemma routing {
    invariant issue_to: forall (e: eIssue, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant answer_to: forall (e: eAnswer, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant op_to: forall (e: eOp, m: machine) :: sent e && e targets m ==> m is Port;
    invariant respond_to: forall (e: eRespond, m: machine) :: sent e && e targets m ==> m is Port;
    invariant remove_to: forall (e: eRemove, m: machine) :: sent e && e targets m ==> m is Port;
    invariant applied_to: forall (e: eApplied, m: machine) :: sent e && e targets m ==> m is Port;
    invariant apply_to: forall (e: eApply, m: machine) :: sent e ==> e.from is Port && (e targets m ==> m == mem());
}
// The count condition of DataInvariant: a free register has its eIssue coming; a busy one has its op in exactly one
// place, and only one op of opQ[p] not done
Lemma one_at_a_time {
    invariant unstarted: forall (p: Proc, r: int) :: p is Start ==> !issueIn(p, r) && !opIn(p, r) &&
        !slotted(p, r) && !answerIn(p, r);
    invariant free: forall (p: Proc, r: int) :: !(p is Start) && r in p.regFile && p.regFile[r].op == Free ==>
        issueIn(p, r) && !opIn(p, r) && !slotted(p, r) && !answerIn(p, r);
    invariant issue: forall (e: eIssue, p: Proc) :: inflight e && e targets p ==> !(p is Start) &&
        e.reg in p.regFile && p.regFile[e.reg].op == Free;
    invariant one_issue: forall (e: eIssue, f: eIssue, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p && e.reg == f.reg ==> e == f;
    invariant op: forall (e: eOp, t: Port) :: inflight e && e targets t ==> !(owner(t) is Start) &&
        e.reg in owner(t).regFile && owner(t).regFile[e.reg] == e.req && !slotted(owner(t), e.reg) &&
        !answerIn(owner(t), e.reg);
    invariant one_op: forall (e: eOp, f: eOp, t: Port) :: inflight e && inflight f && e targets t && f targets t &&
        e.reg == f.reg ==> e == f;
    invariant slot: forall (t: Port, r: int) :: !(t is Start) && r in t.slot ==> inQ(t, t.slot[r]) &&
        t.ops[t.slot[r]].reg == r && !t.ops[t.slot[r]].done && !(owner(t) is Start) && r in owner(t).regFile &&
        owner(t).regFile[r] == t.ops[t.slot[r]].req && !answerIn(owner(t), r);
    invariant undone: forall (t: Port, n: int) :: inQ(t, n) && !t.ops[n].done ==> t.ops[n].reg in t.slot &&
        t.slot[t.ops[n].reg] == n;
    invariant respond: forall (e: eRespond, t: Port) :: inflight e && e targets t ==> !(t is Start) && e.reg in t.slot;
    invariant one_respond: forall (e: eRespond, f: eRespond, t: Port) :: inflight e && inflight f && e targets t &&
        f targets t && e.reg == f.reg ==> e == f;
    invariant answer: forall (e: eAnswer, p: Proc) :: inflight e && e targets p ==> !(p is Start) &&
        e.reg in p.regFile && p.regFile[e.reg].op != Free;
    invariant one_answer: forall (e: eAnswer, f: eAnswer, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p && e.reg == f.reg ==> e == f;
    invariant busy: forall (p: Proc, r: int) :: !(p is Start) && r in p.regFile && p.regFile[r].op != Free ==>
        opIn(p, r) || slotted(p, r) || answerIn(p, r);
    invariant removing: forall (t: Port) :: t is Removing ==> inQ(t, t.first) && t.ops[t.first].done;
}
// The rest of DataInvariant: RegFileTypeInvariant, opQ \in [Proc -> Seq(...)], mem \in [Adr -> Val]
Theorem DataInvariant {
    invariant regfile: forall (p: Proc, r: int) :: !(p is Start) ==> (r in p.regFile) == (r in regs()) &&
        (r in p.regFile ==> isRegVal(p.regFile[r]));
    invariant opq: forall (t: Port, n: int) :: inQ(t, n) ==> n in t.ops && isReq(t.ops[n].req) &&
        t.ops[n].reg in regs();
    invariant bounds: forall (t: Port) :: !(t is Start) ==> 0 <= t.first && t.first <= t.next;
    invariant mem: forall (m: Mem, a: int) :: !(m is Start) ==> (a in m.mem) == (a in adrs()) &&
        (a in m.mem ==> m.mem[a] in vals());
    invariant op_req: forall (e: eOp) :: sent e ==> isReq(e.req) && e.reg in regs();
    invariant answer_val: forall (e: eAnswer) :: sent e ==> e.val in vals();
    invariant apply_req: forall (e: eApply) :: sent e ==> isReq(e.req);
}
// Spec Serial's memory is the Mem's, where it has seen it
Theorem Sequential {
    invariant mem: forall (a: int) :: a in Serial.mem ==> !(mem() is Start) && Serial.mem[a] == mem().mem[a];
}

// MCInnerSequential.cfg: INVARIANT DataInvariant, for one register, one address, two values, two processors, opQ[p]
// at most 2 long; here any, and spec Serial besides. PROPERTY AlwaysResponds (a busy register is freed) is PTst's
// spec Responds
Proof MCInnerSequential_cfg {
    prove setup, routing, one_at_a_time, DataInvariant, Sequential;
}
