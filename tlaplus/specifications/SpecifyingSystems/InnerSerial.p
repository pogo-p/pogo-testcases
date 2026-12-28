// InnerSerial.tla (AdvancedExamples, on RegisterInterface.tla; SerialMemory.tla hides it) as P: a serial memory, a Proc
// machine per processor (regFile[p]) and the Memory, holding every processor's opQ and opOrder, as Serializable reads
// them all in one step. IssueRequest(p, req, reg) is the Proc's eIssue step, one per free register, sending the request
// to the Memory, which appends it to opQ[p] (eOp); RespondToRd and RespondToWr are the Memory's eRespond step; Internal
// is its eInternal step, adding a pair to opOrder. P differs: Serializable' is how the Memory works, not a guard it
// tests: it keeps one serialization, the order ops were issued in (nr), a read's source is the last write to its
// address issued before it (last), InitWr if none, and opOrder only gets (that write, op) pairs, at will; so the program
// has those of InnerSerial's behaviours whose order is the issue order (a guard would search every order of every op
// ever issued), and drops the fairness that orders every pair of ops.
// opQ[p][i] is ops[(proc = p, idx = i)], a reg of Done is done = true, InitWr a source whose proc is null; regFile[p]
// changes when the Proc takes the answer. Spec Serial checks that each read returns the last write issued before it.

enum tOp { Free, Rd, Wr }
type tReg = (op: tOp, adr: int, val: int);                       // RegValue
type tId = (proc: Proc, idx: int);                               // opId; InitWr has proc null
type tVal = (req: tReg, reg: int, done: bool, src: tId, nr: int); // opVal; nr: its place in the serialization

event eIssue: (reg: int);                         // p's own step: IssueRequest(p, _, reg)
event eOp: (from: Proc, reg: int, req: tReg);     // to the Memory
event eRespond: (p: Proc, reg: int);              // the Memory's own step: RespondToRd or RespondToWr
event eInternal: (a: tId, b: tId);                // the Memory's own step: Internal, ordering a before b
event eAnswer: (reg: int, val: int);              // to p: regFile[p][reg] is Free, with val for a read
event eIssued: (p: Proc, reg: int);               // told to specs
event eFreed: (p: Proc, reg: int);
event eOrdered: (id: tId, req: tReg);             // the Memory took an op into opQ
event eRead: (id: tId, val: int);                 // a read's answer

// Reg, Adr, Val, InitMem
pure regs(): set[int];
pure adrs(): set[int];
pure vals(): set[int];
pure initMem(a: int): int;
init-condition sizeof(regs()) > 0 && sizeof(adrs()) > 0 && sizeof(vals()) > 0;
init-condition forall (a: int) :: a in adrs() ==> initMem(a) in vals();
pure memory(): Memory;
init-condition memory() is Memory && forall (m: Memory) :: m == memory();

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
        send memory(), eOp, (from = this, reg = reg, req = req);
    }
}

machine Memory {
    var ops: map[tId, tVal];                 // opQ: opId's ops
    var len: map[Proc, int];                 // Len(opQ[p])
    var slot: map[(p: Proc, reg: int), int]; // the idx of reg's op not yet done, which TLA finds by CHOOSE
    var last: map[int, tId];                 // the last write to each address issued
    var count: int;                          // ops issued: the serialization's next number
    var opOrder: set[(a: tId, b: tId)];
    start state Start {
        entry { // opQ = [p \in Proc |-> << >>], opOrder = {}
            ops = default(map[tId, tVal]);
            len = default(map[Proc, int]);
            slot = default(map[(p: Proc, reg: int), int]);
            last = default(map[int, tId]);
            count = 0;
            opOrder = default(set[(a: tId, b: tId)]);
            goto Serving;
        }
    }
    state Serving {
        on eOp do (m: (from: Proc, reg: int, req: tReg)) { // IssueRequest's opQ' and UpdateOpOrder
            var id: tId;
            var src: tId;
            if (!(m.from in len)) {
                len[m.from] = 0;
            }
            id = (proc = m.from, idx = len[m.from]);
            if (m.req.adr in last) {
                src = last[m.req.adr];
            }
            if (m.req.op == Wr) {
                last[m.req.adr] = id;
            }
            ops[id] = (req = m.req, reg = m.reg, done = false, src = src, nr = count);
            len[m.from] = len[m.from] + 1;
            slot[(p = m.from, reg = m.reg)] = id.idx;
            count = count + 1;
            announce eOrdered, (id = id, req = m.req);
            send this, eRespond, (p = m.from, reg = m.reg);
            if (src.proc != default(Proc) && $) {
                send this, eInternal, (a = src, b = id);
            }
        }
        on eRespond do (m: (p: Proc, reg: int)) { // RespondToRd, RespondToWr
            var id: tId;
            var o: tVal;
            id = (proc = m.p, idx = slot[(p = m.p, reg = m.reg)]);
            o = ops[id];
            slot -= ((p = m.p, reg = m.reg));
            if (o.req.op == Rd) {
                if (o.src.proc == default(Proc)) {
                    o.req.val = initMem(o.req.adr);
                } else {
                    o.req.val = ops[o.src].req.val;
                }
                announce eRead, (id = id, val = o.req.val);
            }
            o.done = true;
            ops[id] = o;
            send m.p, eAnswer, (reg = m.reg, val = o.req.val);
        }
        on eInternal do (m: (a: tId, b: tId)) { // Internal
            opOrder += ((a = m.a, b = m.b));
        }
    }
}

// Serializable, by the issue order: a read returns the last write to its address issued before it, else InitMem
spec Serial observes eOrdered, eRead {
    var mem: map[int, int];            // the writes issued so far, by address
    var expect: map[tId, int];         // each read's value, where a write before it was issued
    var unwritten: map[tId, int];      // the address of each read with no write before it
    start state Watching {
        on eOrdered do (m: (id: tId, req: tReg)) {
            if (m.req.op == Wr) {
                mem[m.req.adr] = m.req.val;
            } else if (m.req.adr in mem) {
                expect[m.id] = mem[m.req.adr];
            } else {
                unwritten[m.id] = m.req.adr;
            }
        }
        on eRead do (m: (id: tId, val: int)) {
            if (m.id in expect) {
                assert m.val == expect[m.id], "a read not of the last write issued before it";
            } else {
                assert m.id in unwritten && m.val == initMem(unwritten[m.id]), "a read not of InitMem";
            }
        }
    }
}
init-condition Serial.mem == default(map[int, int]) && Serial.expect == default(map[tId, int]) &&
    Serial.unwritten == default(map[tId, int]);

// Request and RegValue; oi \in opId
pure isReq(r: tReg): bool = r.op != Free && r.adr in adrs() && r.val in vals();
pure isRegVal(r: tReg): bool = r.adr in adrs() && r.val in vals();
pure isOp(i: tId): bool = !(memory() is Start) && i.proc is Proc && i.proc in memory().len && 0 <= i.idx &&
    i.idx < memory().len[i.proc];
// regFile[p][reg] is busy: its op on the way to the Memory, in opQ[p] not done, or its answer on the way
pure opIn(p: Proc, r: int): bool = exists (e: eOp) :: inflight e && e.from == p && e.reg == r;
pure slotted(p: Proc, r: int): bool = !(memory() is Start) && (p = p, reg = r) in memory().slot;
pure slotOp(p: Proc, r: int): tId = (proc = p, idx = memory().slot[(p = p, reg = r)]);
pure answerIn(p: Proc, r: int): bool = exists (e: eAnswer) :: inflight e && e targets p && e.reg == r;
pure issueIn(p: Proc, r: int): bool = exists (e: eIssue) :: inflight e && e targets p && e.reg == r;

Lemma setup {
    invariant sizes: sizeof(regs()) > 0 && sizeof(adrs()) > 0 && sizeof(vals()) > 0;
    invariant init_mem: forall (a: int) :: a in adrs() ==> initMem(a) in vals();
    invariant one_memory: memory() is Memory && forall (m: Memory) :: m == memory();
}
Lemma routing {
    invariant issue_to: forall (e: eIssue, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant answer_to: forall (e: eAnswer, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant op_to: forall (e: eOp, m: machine) :: sent e ==> e.from is Proc && (e targets m ==> m == memory());
    invariant respond_to: forall (e: eRespond, m: machine) :: sent e ==> e.p is Proc && (e targets m ==> m == memory());
    invariant internal_to: forall (e: eInternal, m: machine) :: sent e && e targets m ==> m == memory();
}
// The count condition of DataInvariant: a free register has its eIssue coming; a busy one has its op in exactly one
// place, and one op of opQ[p] not done
Lemma one_at_a_time {
    invariant unstarted: forall (p: Proc, r: int) :: p is Start ==> !issueIn(p, r) && !opIn(p, r) &&
        !slotted(p, r) && !answerIn(p, r);
    invariant free: forall (p: Proc, r: int) :: !(p is Start) && r in p.regFile && p.regFile[r].op == Free ==>
        issueIn(p, r) && !opIn(p, r) && !slotted(p, r) && !answerIn(p, r);
    invariant issue: forall (e: eIssue, p: Proc) :: inflight e && e targets p ==> !(p is Start) &&
        e.reg in p.regFile && p.regFile[e.reg].op == Free;
    invariant one_issue: forall (e: eIssue, f: eIssue, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p && e.reg == f.reg ==> e == f;
    invariant op: forall (e: eOp) :: inflight e ==> !(e.from is Start) && e.reg in e.from.regFile &&
        e.from.regFile[e.reg] == e.req && !slotted(e.from, e.reg) && !answerIn(e.from, e.reg);
    invariant one_op: forall (e: eOp, f: eOp) :: inflight e && inflight f && e.from == f.from && e.reg == f.reg ==>
        e == f;
    invariant slot: forall (p: Proc, r: int) :: slotted(p, r) ==> isOp(slotOp(p, r)) &&
        memory().ops[slotOp(p, r)].reg == r && !memory().ops[slotOp(p, r)].done && !(p is Start) &&
        r in p.regFile && p.regFile[r] == memory().ops[slotOp(p, r)].req && !answerIn(p, r);
    invariant undone: forall (i: tId) :: isOp(i) && !memory().ops[i].done ==> slotted(i.proc, memory().ops[i].reg) &&
        memory().slot[(p = i.proc, reg = memory().ops[i].reg)] == i.idx;
    invariant respond: forall (e: eRespond) :: inflight e ==> slotted(e.p, e.reg);
    invariant one_respond: forall (e: eRespond, f: eRespond) :: inflight e && inflight f && e.p == f.p &&
        e.reg == f.reg ==> e == f;
    invariant answer: forall (e: eAnswer, p: Proc) :: inflight e && e targets p ==> !(p is Start) &&
        e.reg in p.regFile && p.regFile[e.reg].op != Free;
    invariant one_answer: forall (e: eAnswer, f: eAnswer, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p && e.reg == f.reg ==> e == f;
    invariant busy: forall (p: Proc, r: int) :: !(p is Start) && r in p.regFile && p.regFile[r].op != Free ==>
        opIn(p, r) || slotted(p, r) || answerIn(p, r);
}
// The rest of DataInvariant: the types, opOrder \subseteq opId \X opId, and each done read's source is in
// goodSource, its value that source's (InitMem's for InitWr)
Theorem DataInvariant {
    invariant regfile: forall (p: Proc, r: int) :: !(p is Start) ==> (r in p.regFile) == (r in regs()) &&
        (r in p.regFile ==> isRegVal(p.regFile[r]));
    invariant ops: forall (i: tId) :: isOp(i) ==> i in memory().ops && isReq(memory().ops[i].req) &&
        memory().ops[i].reg in regs() && memory().ops[i].nr < memory().count;
    invariant only_ops: forall (i: tId) :: !(memory() is Start) && i in memory().ops ==> isOp(i);
    invariant lens: forall (p: Proc) :: !(memory() is Start) && p in memory().len ==> memory().len[p] >= 0;
    invariant op_req: forall (e: eOp) :: sent e ==> isReq(e.req) && e.reg in regs();
    invariant answer_val: forall (e: eAnswer) :: sent e ==> e.val in vals();
    invariant last: forall (a: int) :: !(memory() is Start) && a in memory().last ==> isOp(memory().last[a]) &&
        memory().ops[memory().last[a]].req.op == Wr && memory().ops[memory().last[a]].req.adr == a;
    invariant last_max: forall (w: tId) :: isOp(w) && memory().ops[w].req.op == Wr ==>
        memory().ops[w].req.adr in memory().last &&
        memory().ops[w].nr <= memory().ops[memory().last[memory().ops[w].req.adr]].nr;
    invariant source: forall (i: tId) :: isOp(i) && memory().ops[i].req.op == Rd ==>
        (memory().ops[i].src.proc == default(Proc) || (isOp(memory().ops[i].src) &&
        memory().ops[memory().ops[i].src].req.op == Wr &&
        memory().ops[memory().ops[i].src].req.adr == memory().ops[i].req.adr &&
        memory().ops[memory().ops[i].src].nr < memory().ops[i].nr));
    invariant source_val: forall (i: tId) :: isOp(i) && memory().ops[i].req.op == Rd && memory().ops[i].done ==>
        (memory().ops[i].src.proc == default(Proc) ==> memory().ops[i].req.val == initMem(memory().ops[i].req.adr)) &&
        (memory().ops[i].src.proc != default(Proc) ==>
            memory().ops[i].req.val == memory().ops[memory().ops[i].src].req.val);
    invariant order: forall (o: (a: tId, b: tId)) :: !(memory() is Start) && o in memory().opOrder ==> isOp(o.a) &&
        isOp(o.b) && memory().ops[o.a].nr < memory().ops[o.b].nr;
    invariant internal: forall (e: eInternal) :: sent e ==> isOp(e.a) && isOp(e.b) &&
        memory().ops[e.a].nr < memory().ops[e.b].nr;
}
// Serializable with R the issue order (nr): it holds opOrder (order) and each processor's ops in idx order, and no
// write to a read's address falls between its source and it; spec Serial's view checks the values read
Theorem Serializable {
    invariant idx_order: forall (i: tId, j: tId) :: isOp(i) && isOp(j) && i.proc == j.proc && i.idx < j.idx ==>
        memory().ops[i].nr < memory().ops[j].nr;
    invariant no_between: forall (i: tId, w: tId) :: isOp(i) && isOp(w) && memory().ops[i].req.op == Rd &&
        memory().ops[w].req.op == Wr && memory().ops[w].req.adr == memory().ops[i].req.adr &&
        memory().ops[w].nr < memory().ops[i].nr ==> memory().ops[i].src.proc != default(Proc) &&
        memory().ops[w].nr <= memory().ops[memory().ops[i].src].nr;
    invariant mem: forall (a: int) :: (a in Serial.mem) == (!(memory() is Start) && a in memory().last) &&
        (a in Serial.mem ==> Serial.mem[a] == memory().ops[memory().last[a]].req.val);
    invariant expect: forall (i: tId) :: i in Serial.expect ==> isOp(i) && memory().ops[i].req.op == Rd &&
        memory().ops[i].src.proc != default(Proc) && Serial.expect[i] == memory().ops[memory().ops[i].src].req.val;
    invariant unwritten: forall (i: tId) :: i in Serial.unwritten ==> isOp(i) && memory().ops[i].req.op == Rd &&
        memory().ops[i].src.proc == default(Proc) && Serial.unwritten[i] == memory().ops[i].req.adr;
    invariant reads: forall (i: tId) :: isOp(i) && memory().ops[i].req.op == Rd ==> i in Serial.expect ||
        i in Serial.unwritten;
}

// MCInnerSerial.cfg: INVARIANT DataInvariant, for one register, one address, two values, two processors, opQ[p] at
// most 1 long, InitMem any; here any. PROPERTY AlwaysResponds (a busy register is freed, each op done) is PTst's spec
// Responds. Serializable holds of every state with R the issue order, the one serialization the Memory works by
Proof MCInnerSerial_cfg {
    prove setup, routing, one_at_a_time, DataInvariant, Serializable;
}
