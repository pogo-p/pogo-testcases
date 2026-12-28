// Boulanger.tla as P: Moses and Patkin's boulangerie algorithm, the bakery algorithm (Bakery.p, the same machines and
// states) where e3 takes max + 1, a process that took 1 waits only for those numbered below it, and w2 also lets it
// past a number that changed since its last read (TLA's previous, -1 being looked = false). Process ids are TLA's
// 1..N. P differs as Bakery.p does: a read or write takes effect when the register serves it.

event eWriteFlag: (from: Proc, up: bool);
event eWriteNum: (from: Proc, v: int);
event eWritten;
event eReadFlag: (from: Proc, of: Proc);
event eFlag: (of: Proc, up: bool);
event eScanNum: (from: Proc, of: Proc); // e2's read
event eReadNum: (from: Proc, of: Proc); // w2's
event eNum: (of: Proc, v: int);
event eExit: (p: Proc); // a process's own step out of the critical section, sent as it enters

pure procs(): set[machine]; // Procs
pure flag(p: Proc): Flag;
pure num(p: Proc): Num;
pure id(p: Proc): int;      // \prec breaks ties between equal numbers by process
pure maxNat(): int;         // Nat <- 0..MaxNat in check worlds; any bound in proofs
pure below(p: Proc): set[machine]; // 1..(self-1)
init-condition forall (p: Proc, m: machine) :: m in below(p) == (m is Proc && id(m as Proc) < id(p));
init-condition forall (m: machine) :: m in procs() == (m is Proc);
init-condition forall (p: Proc) :: flag(p) is Flag && num(p) is Num;
init-condition forall (p: Proc, q: Proc) :: p != q ==> flag(p) != flag(q) && num(p) != num(q) && id(p) != id(q);
init-condition 0 < maxNat() && maxNat() < 10000; // what choose takes

machine Flag {
    var up: bool;
    start state Serving {
        on eWriteFlag do (m: (from: Proc, up: bool)) {
            up = m.up;
            send m.from, eWritten;
        }
        on eReadFlag do (m: (from: Proc, of: Proc)) { send m.from, eFlag, (of = m.of, up = up); }
    }
}
init-condition forall (f: Flag) :: !f.up;

machine Num {
    var v: int;
    start state Serving {
        on eWriteNum do (m: (from: Proc, v: int)) {
            v = m.v;
            send m.from, eWritten;
        }
        on eScanNum do (m: (from: Proc, of: Proc)) { send m.from, eNum, (of = m.of, v = v); }
        on eReadNum do (m: (from: Proc, of: Proc)) { send m.from, eNum, (of = m.of, v = v); }
    }
}
init-condition forall (n: Num) :: n.v == 0;
init-condition forall (p: Proc) :: sizeof(p.unchecked) == 0 && p.max == 0 && p.mine == 0 && p.previous == 0 &&
    !p.looked;

machine Proc {
    var unchecked: set[machine];
    var max: int;
    var nxt: machine; // the process w1 and w2 look at, e2's too
    var mine: int;    // num[self] as last written
    var previous: int; // num[nxt] as w2 last read it, if looked
    var looked: bool;

    start state Start { // ncs
        entry { E1(); }
    }
    state Flipping { // e1, a flicker of flag[self]
        on eWritten do { E1(); }
    }
    state Raising { // e1's last write; once it is served, e2 with everyone unchecked
        on eWritten do { E2(); }
    }
    state Scanning { // e2: num[nxt] read
        on eNum do (m: (of: Proc, v: int)) {
            if (m.v > max) {
                max = m.v;
            }
            E2();
        }
    }
    state Picking { // e3, a flicker of num[self]
        on eWritten do { E3(); }
    }
    state Taking { // e3's last write, a number above max
        on eWritten do { E4(); }
    }
    state Wavering { // e4, a flicker of flag[self]
        on eWritten do { E4(); }
    }
    state Lowering { // e4's last write; once it is served, w1 with everyone unchecked
        on eWritten do { W1(); }
    }
    state ReadingFlag { // w1: await ~flag[nxt]
        on eFlag do (m: (of: Proc, up: bool)) {
            if (m.up) {
                W1();
            } else {
                looked = false;
                send num(nxt as Proc), eReadNum, (from = this, of = nxt as Proc);
                goto ReadingNum;
            }
        }
    }
    state ReadingNum { // w2: past num[nxt] = 0, <<num[self], self>> \prec <<num[nxt], nxt>>, or a changed num[nxt]
        on eNum do (m: (of: Proc, v: int)) {
            if (m.v == 0 || mine < m.v || (mine == m.v && id(this) < id(nxt as Proc)) || (looked && m.v != previous)) {
                unchecked -= (nxt);
                W1();
            } else {
                previous = m.v;
                looked = true;
                send num(nxt as Proc), eReadNum, (from = this, of = nxt as Proc);
            }
        }
    }
    state Critical { // cs
        on eExit do { Exit(); }
    }
    state Leaving { // exit, a flicker of num[self]
        on eWritten do { Exit(); }
    }
    state Resetting { // exit's last write, num[self] := 0, then ncs
        on eWritten do {
            if ($) { // ncs: a process may stay there for good
                goto Stopped;
            }
            E1();
        }
    }
    state Stopped {}

    fun E1() {
        if ($) {
            send flag(this), eWriteFlag, (from = this, up = $);
            goto Flipping;
        }
        unchecked = procs();
        unchecked -= (this);
        max = 0;
        send flag(this), eWriteFlag, (from = this, up = true);
        goto Raising;
    }
    fun E2() {
        if (sizeof(unchecked) == 0) {
            E3();
            return;
        }
        nxt = choose(unchecked);
        unchecked -= (nxt);
        send num(nxt as Proc), eScanNum, (from = this, of = nxt as Proc);
        goto Scanning;
    }
    fun E3() {
        if ($) {
            mine = choose(maxNat() + 1);
            send num(this), eWriteNum, (from = this, v = mine);
            goto Picking;
        }
        mine = max + 1;
        send num(this), eWriteNum, (from = this, v = mine);
        goto Taking;
    }
    fun E4() {
        if ($) {
            send flag(this), eWriteFlag, (from = this, up = $);
            goto Wavering;
        }
        if (mine == 1) {
            unchecked = below(this);
        } else {
            unchecked = procs();
            unchecked -= (this);
        }
        send flag(this), eWriteFlag, (from = this, up = false);
        goto Lowering;
    }
    fun W1() {
        if (sizeof(unchecked) == 0) {
            send this, eExit, (p = this,);
            goto Critical;
        }
        nxt = choose(unchecked);
        send flag(nxt as Proc), eReadFlag, (from = this, of = nxt as Proc);
        goto ReadingFlag;
    }
    fun Exit() {
        if ($) {
            mine = choose(maxNat() + 1);
            send num(this), eWriteNum, (from = this, v = mine);
            goto Leaving;
        }
        mine = 0;
        send num(this), eWriteNum, (from = this, v = 0);
        goto Resetting;
    }
}

Lemma memory {
    invariant all_procs: forall (m: machine) :: m in procs() == (m is Proc);
    invariant registers: forall (p: Proc) :: flag(p) is Flag && num(p) is Num;
    invariant own: forall (p: Proc, q: Proc) :: p != q ==> flag(p) != flag(q) && num(p) != num(q) && id(p) != id(q);
    invariant bound: 0 < maxNat() && maxNat() < 10000;
    invariant others: forall (p: Proc, m: machine) :: m in p.unchecked ==> m is Proc && m != p;
    invariant next: forall (p: Proc) :: (p is Scanning || p is ReadingFlag || p is ReadingNum) ==>
        p.nxt is Proc && p.nxt != p;
    invariant w_next: forall (p: Proc) :: (p is ReadingFlag || p is ReadingNum) ==> p.nxt in p.unchecked;
    invariant e2_next: forall (p: Proc) :: p is Scanning ==> !(p.nxt in p.unchecked);
    invariant below_id: forall (p: Proc, m: machine) :: m in below(p) == (m is Proc && id(m as Proc) < id(p));
    invariant full: forall (p: Proc, q: Proc) :: q != p && (p is Raising || (p is Lowering &&
        (p.mine != 1 || id(q) < id(p)))) ==> q in p.unchecked;
    invariant critical: forall (p: Proc, m: machine) :: p is Critical ==> !(m in p.unchecked);
}
// Requests go to the registers of the process they name, answers to the process that asked
Lemma routing {
    invariant write_flag: forall (e: eWriteFlag, m: machine) :: sent e ==>
        e.from is Proc && (e targets m ==> m == flag(e.from));
    invariant write_num: forall (e: eWriteNum, m: machine) :: sent e ==>
        e.from is Proc && (e targets m ==> m == num(e.from));
    invariant read_flag: forall (e: eReadFlag, m: machine) :: sent e ==>
        e.from is Proc && e.of is Proc && (e targets m ==> m == flag(e.of));
    invariant scan_num: forall (e: eScanNum, m: machine) :: sent e ==>
        e.from is Proc && e.of is Proc && (e targets m ==> m == num(e.of));
    invariant read_num: forall (e: eReadNum, m: machine) :: sent e ==>
        e.from is Proc && e.of is Proc && (e targets m ==> m == num(e.of));
    invariant told_flag: forall (e: eFlag) :: sent e ==> e.of is Proc;
    invariant told_num: forall (e: eNum) :: sent e ==> e.of is Proc;
    invariant answers: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eWritten || e is eFlag || e is eNum || e is eExit) ==> m is Proc;
}

pure writingFlag(p: Proc): bool = p is Flipping || p is Raising || p is Wavering || p is Lowering;
pure writingNum(p: Proc): bool = p is Picking || p is Taking || p is Leaving || p is Resetting;
// A process has one request or answer on its way at most, the one its state waits for
Lemma one_at_a_time {
    invariant write_flag: forall (e: eWriteFlag) :: inflight e ==> writingFlag(e.from);
    invariant write_num: forall (e: eWriteNum) :: inflight e ==> writingNum(e.from) && e.v == e.from.mine;
    invariant written: forall (e: eWritten, p: Proc) :: inflight e && e targets p ==> writingFlag(p) || writingNum(p);
    invariant read_flag: forall (e: eReadFlag) :: inflight e ==> e.from is ReadingFlag && e.of == e.from.nxt;
    invariant scan_num: forall (e: eScanNum) :: inflight e ==> e.from is Scanning && e.of == e.from.nxt;
    invariant read_num: forall (e: eReadNum) :: inflight e ==> e.from is ReadingNum && e.of == e.from.nxt;
    invariant told_flag: forall (e: eFlag, p: Proc) :: inflight e && e targets p ==> p is ReadingFlag && e.of == p.nxt;
    invariant told_num: forall (e: eNum, p: Proc) :: inflight e && e targets p ==>
        (p is Scanning || p is ReadingNum) && e.of == p.nxt;
    invariant leave: forall (e: eExit, p: Proc) :: inflight e && e targets p ==> p is Critical && e.p == p;
    invariant one_leave: forall (e: eExit, f: eExit, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant one_write_flag: forall (e: eWriteFlag, f: eWriteFlag) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_write_num: forall (e: eWriteNum, f: eWriteNum) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_written: forall (e: eWritten, f: eWritten, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant flag_or_written: forall (e: eWriteFlag, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant num_or_written: forall (e: eWriteNum, f: eWritten) :: inflight e && inflight f ==> !(f targets e.from);
    invariant one_read_flag: forall (e: eReadFlag, f: eReadFlag) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_scan_num: forall (e: eScanNum, f: eScanNum) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_read_num: forall (e: eReadNum, f: eReadNum) :: inflight e && inflight f && e.from == f.from ==>
        e == f;
    invariant one_flag: forall (e: eFlag, f: eFlag, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant one_num: forall (e: eNum, f: eNum, p: Proc) ::
        inflight e && inflight f && e targets p && f targets p ==> e == f;
    invariant flag_or_told: forall (e: eReadFlag, f: eFlag) :: inflight e && inflight f ==> !(f targets e.from);
    invariant num_or_told: forall (e: eReadNum, f: eNum) :: inflight e && inflight f ==> !(f targets e.from);
    invariant scan_or_told: forall (e: eScanNum, f: eNum) :: inflight e && inflight f ==> !(f targets e.from);
}

// TLA's pc, from the P state and whether the register holds what the process's last write means: once it does, the
// step is as good as done (a flicker may get there first)
pure idle(p: Proc): bool = p is Start || p is Flipping || p is Stopped || p is Leaving || p is Resetting ||
    (p is Raising && !flag(p).up); // ncs, e1, exit
pure atE2(p: Proc): bool = (p is Raising && flag(p).up) || p is Scanning;
pure atE3(p: Proc): bool = p is Picking || (p is Taking && num(p).v != p.mine);
pure atE4(p: Proc): bool = (p is Taking && num(p).v == p.mine) || p is Wavering || (p is Lowering && flag(p).up);
pure atW(p: Proc): bool = (p is Lowering && !flag(p).up) || p is ReadingFlag || p is ReadingNum; // w1, w2
// w2: past the flag of nxt, the read of its number not yet passed
pure atW2(p: Proc): bool = p is ReadingNum ||
    (p is ReadingFlag && exists (e: eFlag) :: inflight e && e targets p && !e.up);
// the await at w2 lets p past a number v of nxt's
pure passes(p: Proc, v: int): bool = v == 0 || p.mine < v || (p.mine == v && id(p) < id(p.nxt as Proc)) ||
    (p.looked && v != p.previous);
// i in unchecked[j], at e2 and at w1/w2: a read served is TLA's step done
pure unchecked2(j: Proc, i: Proc): bool = i in j.unchecked ||
    (j is Scanning && j.nxt == i && exists (e: eScanNum) :: inflight e && e.from == j);
pure uncheckedW(j: Proc, i: Proc): bool = i in j.unchecked &&
    !(j is ReadingNum && j.nxt == i && exists (e: eNum) :: inflight e && e targets j && passes(j, e.v));
// max[j] >= x, with a number read at e2 and not yet taken in
pure maxAtLeast(j: Proc, x: int): bool = j.max >= x ||
    (j is Scanning && exists (e: eNum) :: inflight e && e targets j && e.v >= x);
// max[j] + 1 = x, likewise
pure maxPlusOne(j: Proc, x: int): bool =
    (j.max + 1 == x && !(j is Scanning && exists (e: eNum) :: inflight e && e targets j && e.v > j.max)) ||
    (j is Scanning && exists (e: eNum) :: inflight e && e targets j && e.v > j.max && e.v + 1 == x);
// Before(i, j), for i at w1, w2 or cs, whose num[i] is mine
pure before(i: Proc, j: Proc): bool = i.mine > 0 && (idle(j) ||
    (atE2(j) && (unchecked2(j, i) || maxAtLeast(j, i.mine) || (id(j) > id(i) && maxPlusOne(j, i.mine)))) ||
    (atE3(j) && (j.max >= i.mine || (id(j) > id(i) && j.max + 1 == i.mine))) ||
    ((atE4(j) || atW(j)) && (i.mine < j.mine || (i.mine == j.mine && id(i) < id(j))) &&
        (atW(j) ==> uncheckedW(j, i))) ||
    (i.mine == 1 && id(i) < id(j)));
pure entered(p: Proc): bool = atE4(p) || atW(p) || p is Critical;

// IInv
Theorem Inv {
    invariant nat: forall (n: Num) :: n.v >= 0;
    invariant nat_written: forall (e: eWriteNum) :: sent e ==> e.v >= 0;
    invariant nat_read: forall (e: eNum) :: sent e ==> e.v >= 0;
    invariant nat_local: forall (p: Proc) :: p.max >= 0 && p.mine >= 0;
    invariant taking: forall (p: Proc) :: p is Taking ==> p.mine == p.max + 1;
    invariant resetting: forall (p: Proc) :: p is Resetting ==> p.mine == 0;
    // num[i] = 0 at ncs, e1 and e2
    invariant num_zero: forall (p: Proc) :: (p is Start || p is Flipping || p is Stopped || p is Raising ||
        p is Scanning) ==> num(p).v == 0;
    // num[i] # 0 from e4 on, and it is the number written
    invariant num_fixed: forall (p: Proc, n: Num) :: n == num(p) && entered(p) ==> p.mine > 0 && n.v == p.mine;
    // flag[i] at e2 and e3
    invariant raising: forall (e: eWriteFlag) :: inflight e ==>
        (e.from is Raising ==> e.up) && (e.from is Lowering ==> !e.up);
    // a write answered was served, and nothing else writes a process's registers
    invariant served: forall (e: eWritten, p: Proc) :: inflight e && e targets p ==> (p is Raising ==> flag(p).up) &&
        (p is Lowering ==> !flag(p).up) && ((p is Taking || p is Resetting) ==> num(p).v == p.mine);
    invariant flag_up: forall (p: Proc, f: Flag) :: f == flag(p) && (atE2(p) || atE3(p)) ==> f.up;
    // a process past another holds Before
    invariant passed: forall (i: Proc, j: Proc) :: (atW(i) || i is Critical) && j != i && !uncheckedW(i, j) ==>
        before(i, j);
    // at w2, nxt can't have read num[i] at e2 or e3 without taking it into max
    invariant w2: forall (i: Proc, j: Proc) :: atW2(i) && j == i.nxt ==>
        (atE2(j) && !unchecked2(j, i) ==> maxAtLeast(j, i.mine)) && (atE3(j) ==> j.max >= i.mine);
    // at w2, a number of nxt's other than the one last read means nxt has chosen again, after reading num[i]
    invariant changed: forall (i: Proc, j: Proc) :: i is ReadingNum && j == i.nxt && i.looked &&
        (exists (e: eReadNum) :: inflight e && e.from == i) && i.previous != num(j).v && entered(j) ==> before(i, j);
    invariant changed_read: forall (i: Proc, j: Proc, e: eNum) :: inflight e && e targets i && i is ReadingNum &&
        j == i.nxt && !passes(i, e.v) && e.v != num(j).v && entered(j) ==> before(i, j);
}
Theorem MutualExclusion {
    invariant mutex: forall (p: Proc, q: Proc) :: p is Critical && q is Critical ==> p == q;
}

// Boulanger.tla's TLAPS theorems: TypeCorrect (P's typing, with nat for Nat) and Spec => []MutualExclusion through IInv
Proof Boulanger_proof {
    prove memory, routing;
    prove one_at_a_time using memory, routing;
    prove Inv, MutualExclusion using memory, routing, one_at_a_time;
}

// MCBoulanger.cfg: INVARIANTS MutualExclusion TypeOK Inv, for 3 processes and numbers below 3; here any number of
// processes and numbers.
Proof MCBoulanger_cfg {
    prove memory, routing;
    prove one_at_a_time using memory, routing;
    prove Inv, MutualExclusion using memory, routing, one_at_a_time;
}