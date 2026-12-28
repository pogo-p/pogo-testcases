// DiskSynod.tla as P: Disk Paxos (Gafni and Lamport): processes agree on a value through disks, with no messages between
// them. A Disk holds a block per process and serves writes and reads, one atomic step each. A Proc's phase is its state:
// 0 Recovering, 1 Preparing, 2 Accepting, 3 Decided. In a phase it writes its block to every disk and, once a disk has
// it, reads every process's block there; it moves on when a majority of disks are read and no block has a ballot as high
// as its own, or else starts a higher ballot. A process that fails forgets all and recovers from its own blocks.
// TLA's dblock is block, and blocksRead is seen with best, the highest block read. Ballots count from 1, 0 for none, as
// in TLA; owner(b) is whose ballot b is. Any number of processes and disks, and any majorities that meet.
// P differs: requests and answers travel, in any order. So they carry the ballot, the phase and boot, which of the
// process's lives they are of, and a disk drops a write older than the block it holds: else a write sent before a crash
// could undo a decided one sent after. A process reads its own block back too, and may give up for want of a ballot.
// verify: timeout=180

type tBlock = (boot: int, mbal: int, bal: int, inp: int);

event eWrite: (from: Proc, block: tBlock);
event eWritten: (disk: Disk, boot: int, mbal: int, second: bool);
event eRead: (from: Proc, of: Proc, boot: int, mbal: int, second: bool);
event eBlock: (disk: Disk, of: Proc, boot: int, mbal: int, second: bool, block: tBlock);
event eReadOwn: (from: Proc, boot: int);
event eOwnBlock: (disk: Disk, boot: int, block: tBlock);
event eEndPhase;                        // a process's own, once it has read one more disk
event eFail;                            // a process's own
event eInput: (p: Proc, v: int);        // told to specs
event eOutput: (p: Proc, v: int);

pure procs(): set[machine];
pure disks(): set[machine];
pure owner(b: int): Proc;
pure maxBallot(): int;
pure isMajority(s: set[machine]): bool; // of disks
pure inputs(): int;                     // Inputs is 0 to one less
init-condition forall (m: machine) :: m in procs() == m is Proc;
init-condition forall (m: machine) :: m in disks() == m is Disk;
init-condition forall (s: set[machine], d: machine) :: isMajority(s) && d in s ==> d is Disk;
init-condition forall (s: set[machine], r: set[machine]) :: isMajority(s) && isMajority(r) ==>
    exists (d: Disk) :: d in s && d in r;
init-condition 0 < inputs() && inputs() <= 10000 && 0 < maxBallot() && maxBallot() <= 10000; // what choose takes
init-condition isMajority(disks());              // for progress

machine Disk {
    var blocks: map[machine, tBlock];
    start state Serving {
        on eWrite do (m: (from: Proc, block: tBlock)) {
            var old: tBlock;
            if (m.from in blocks) {
                old = blocks[m.from];
            }
            if (old.boot < m.block.boot || (old.boot == m.block.boot && (old.mbal < m.block.mbal ||
                (old.mbal == m.block.mbal && old.bal <= m.block.bal)))) {
                blocks[m.from] = m.block;
                send m.from, eWritten,
                    (disk = this, boot = m.block.boot, mbal = m.block.mbal, second = m.block.bal == m.block.mbal);
            }
        }
        on eRead do (m: (from: Proc, of: Proc, boot: int, mbal: int, second: bool)) {
            var block: tBlock;
            if (m.of in blocks) {
                block = blocks[m.of];
            }
            send m.from, eBlock,
                (disk = this, of = m.of, boot = m.boot, mbal = m.mbal, second = m.second, block = block);
        }
        on eReadOwn do (m: (from: Proc, boot: int)) {
            var block: tBlock;
            if (m.from in blocks) {
                block = blocks[m.from];
            }
            send m.from, eOwnBlock, (disk = this, boot = m.boot, block = block);
        }
    }
}
init-condition forall (d: Disk) :: d.blocks == default(map[machine, tBlock]);

machine Proc {
    var input: int;
    var block: tBlock;
    var best: tBlock;                    // the block of the highest bal it knows
    var seen: map[machine, set[machine]]; // per disk, the processes whose block there it read in this phase
    var read: set[machine];              // the disks it has read it all of
    var boot: int;
    var top: int;                        // recovering, the highest mbal of its own

    start state Recovering { // phase 0
        entry {
            var d: machine;
            input = choose(inputs());
            announce eInput, (p = this, v = input);
            foreach (d in disks())
                invariant forall new (e: event) :: e is eReadOwn;
                invariant forall new (e: eReadOwn) :: e.from == this && e.boot == boot;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in disks();
            {
                send d, eReadOwn, (from = this, boot = boot); // Phase0Read
            }
            if ($) {
                send this, eFail;
            }
        }
        on eOwnBlock do (m: (disk: Disk, boot: int, block: tBlock)) {
            if (m.boot != boot) {
                return;
            }
            read += (m.disk);
            if (m.block.mbal > top) {
                top = m.block.mbal;
            }
            if (m.block.bal > best.bal) {
                best = m.block;
            }
            send this, eEndPhase;
        }
        on eEndPhase do { // EndPhase0
            if (isMajority(read)) {
                StartBallot(top, best);
            }
        }
        on eFail do { Fail(); }
        ignore eWritten, eBlock;
    }
    state Preparing { // phase 1
        on eWritten do (m: (disk: Disk, boot: int, mbal: int, second: bool)) {
            if (m.boot == boot && m.mbal == block.mbal && !m.second) {
                ReadAll(m.disk, false);
            }
        }
        on eBlock do (m: (disk: Disk, of: Proc, boot: int, mbal: int, second: bool, block: tBlock)) {
            if (m.boot == boot && m.mbal == block.mbal && !m.second) {
                See(m.disk, m.of, m.block);
            }
        }
        on eEndPhase do { // EndPhase1or2
            if (isMajority(read)) {
                if (best.bal == 0) {
                    best.inp = input;
                }
                block = (boot = boot, mbal = block.mbal, bal = block.mbal, inp = best.inp);
                WriteAll();
                goto Accepting;
            }
        }
        on eFail do { Fail(); }
        ignore eOwnBlock;
    }
    state Accepting { // phase 2
        on eWritten do (m: (disk: Disk, boot: int, mbal: int, second: bool)) {
            if (m.boot == boot && m.mbal == block.mbal && m.second) {
                ReadAll(m.disk, true);
            }
        }
        on eBlock do (m: (disk: Disk, of: Proc, boot: int, mbal: int, second: bool, block: tBlock)) {
            if (m.boot == boot && m.mbal == block.mbal && m.second) {
                See(m.disk, m.of, m.block);
            }
        }
        on eEndPhase do {
            if (isMajority(read)) {
                announce eOutput, (p = this, v = block.inp);
                goto Decided;
            }
        }
        on eFail do { Fail(); }
        ignore eOwnBlock;
    }
    state Decided { // phase 3
        on eFail do { Fail(); }
        ignore eWritten, eBlock, eOwnBlock, eEndPhase;
    }
    state GaveUp { ignore eFail, eWritten, eBlock, eOwnBlock, eEndPhase; }

    // any ballot of its own above b, or none; its block keeps the last proposal it knows
    fun StartBallot(b: int, last: tBlock) {
        var n: int;
        n = 1 + choose(maxBallot());
        if (n <= b || owner(n) != this) {
            goto GaveUp;
        }
        block = (boot = boot, mbal = n, bal = last.bal, inp = last.inp);
        best = block;
        WriteAll();
        goto Preparing;
    }
    fun WriteAll() { // Phase1or2Write
        var d: machine;
        var told: set[machine];
        seen = default(map[machine, set[machine]]);
        read = default(set[machine]);
        foreach (d in disks())
            invariant forall (m: machine) :: m in told ==> exists (e: eWrite) :: sent e && e.from == this && e.block == block;
            invariant forall new (e: event) :: e is eWrite;
            invariant forall new (e: eWrite) :: e.from == this && e.block == block;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in disks();
        {
            send d, eWrite, (from = this, block = block);
            told += (d);
        }
        if (told != disks()) { // never: it tells the proof the loop wrote to them all
            goto GaveUp;
        }
    }
    fun ReadAll(d: Disk, second: bool) {
        var p: machine;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eRead;
            invariant forall new (e: eRead) :: e.from == this && e.boot == boot && e.mbal == block.mbal && e.second == second &&
                e.of is Proc;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m == d;
        {
            send d, eRead, (from = this, of = p as Proc, boot = boot, mbal = block.mbal, second = second);
        }
    }
    fun See(d: Disk, p: Proc, b: tBlock) { // Phase1or2Read
        if (p != this) {
            if (b.mbal >= block.mbal) {
                StartBallot(block.mbal, block);
            }
            if (b.bal > best.bal) {
                best = b;
            }
        }
        if (!(d in seen)) {
            seen[d] = default(set[machine]);
        }
        seen[d] += (p);
        if (seen[d] == procs()) {
            read += (d);
            send this, eEndPhase;
        }
    }
    fun Fail() { // now or later
        if ($$) {
            boot = boot + 1;
            top = 0;
            block = default(tBlock);
            best = default(tBlock);
            read = default(set[machine]);
            goto Recovering;
        }
        send this, eFail;
    }
}
init-condition forall (p: Proc) :: p.boot == 0 && p.block == default(tBlock) && p.best == default(tBlock) &&
    p.read == default(set[machine]) && p.seen == default(map[machine, set[machine]]) && p.top == 0;

// A proposal: the block p writes in phase 2
pure proposal(e: eWrite): bool = sent e && e.block.bal == e.block.mbal;
// p has a ballot and block
pure balloting(p: Proc): bool = p is Preparing || p is Accepting || p is Decided;
// ballot b's owner asked disk d for the blocks, once d had its own
pure asked(d: machine, b: int, second: bool): bool =
    exists (r: eRead) :: sent r && r targets d && r.mbal == b && r.second == second;
// it found there that q hasn't got as far as b
pure cleared(d: machine, b: int, q: machine): bool =
    exists (x: eBlock) :: sent x && x.disk == d && x.of == q && x.mbal == b && x.second && x.block.mbal < b;
// e's process failed, and in a later life went on without it
pure gone(e: eWrite): bool =
    exists (w: eWrite) :: sent w && w.from == e.from && e.block.boot < w.block.boot && w.block.bal < e.block.mbal;

Lemma system {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant all_disks: forall (m: machine) :: m in disks() == m is Disk;
    invariant some_input: 0 < inputs() && inputs() <= 10000;
    invariant some_ballot: 0 < maxBallot() && maxBallot() <= 10000;
    invariant some_disk: isMajority(disks());
    invariant majority_of: forall (s: set[machine], d: machine) :: isMajority(s) && d in s ==> d is Disk;
    invariant majorities_meet: forall (s: set[machine], r: set[machine]) :: isMajority(s) && isMajority(r) ==>
        exists (d: Disk) :: d in s && d in r;
}
// Who sends what to whom, in whose ballot and life
Lemma routing {
    invariant to_disk: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eWrite || e is eRead || e is eReadOwn) ==> m is Disk;
    invariant to_proc: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eWritten || e is eBlock || e is eOwnBlock || e is eFail || e is eEndPhase) ==> m is Proc;
    invariant write: forall (e: eWrite) :: sent e ==> e.from is Proc && 0 < e.block.mbal &&
        owner(e.block.mbal) == e.from && e.block.boot <= e.from.boot;
    invariant written: forall (e: eWritten, m: machine) :: sent e ==> e.disk is Disk && 0 < e.mbal &&
        (e targets m ==> m == owner(e.mbal));
    invariant reads: forall (e: eRead) :: sent e ==> e.from is Proc && e.of is Proc && 0 < e.mbal &&
        e.from == owner(e.mbal) && e.boot <= e.from.boot;
    invariant block: forall (e: eBlock, m: machine) :: sent e ==> e.disk is Disk && e.of is Proc && 0 < e.mbal &&
        (e targets m ==> m == owner(e.mbal));
    invariant read_own: forall (e: eReadOwn) :: sent e ==> e.from is Proc && e.boot <= e.from.boot;
    invariant own_block: forall (e: eOwnBlock, p: Proc) :: sent e && e targets p ==> e.disk is Disk && e.boot <= p.boot;
    invariant read_disks: forall (p: Proc, d: machine) :: d in p.read ==> d is Disk;
    invariant mine: forall (p: Proc) :: balloting(p) ==> 0 < p.block.mbal && owner(p.block.mbal) == p && p.block.boot == p.boot;
}
// What a process sent in its life is of no higher ballot than it has now
Lemma lives {
    invariant new_life: forall (p: Proc, e: eWrite, r: eRead) :: p is Recovering ==>
        (sent e && e.from == p ==> e.block.boot < p.boot) && (sent r && r.from == p ==> r.boot < p.boot);
    invariant newest: forall (p: Proc, e: eWrite) :: balloting(p) && sent e && e.from == p && e.block.boot == p.boot ==>
        e.block.mbal <= p.block.mbal;
    invariant newest_read: forall (p: Proc, r: eRead) :: balloting(p) && sent r && r.from == p && r.boot == p.boot ==>
        r.mbal <= p.block.mbal;
}
// A block's proposal isn't of a higher ballot than the block
Lemma ballots {
    invariant second: forall (p: Proc) :: p is Accepting || p is Decided ==> p.block.bal == p.block.mbal;
    invariant first: forall (p: Proc) :: p is Preparing ==> p.block.bal <= p.best.bal && p.best.bal < p.block.mbal;
    invariant recovering: forall (p: Proc) :: p is Recovering ==> p.best.bal <= p.top;
    invariant counted: forall (p: Proc) :: 0 <= p.top && 0 <= p.best.bal && 0 <= p.block.bal && 0 <= p.boot;
    invariant at_disk: forall (d: Disk, m: machine) :: m in d.blocks ==> 0 < d.blocks[m].mbal && 0 <= d.blocks[m].bal &&
        d.blocks[m].bal <= d.blocks[m].mbal;
    invariant in_write: forall (e: eWrite) :: sent e ==> 0 <= e.block.boot && 0 <= e.block.bal && e.block.bal <= e.block.mbal;
    invariant in_block: forall (x: eBlock) :: sent x ==> 0 <= x.block.bal && x.block.bal <= x.block.mbal;
    invariant in_own_block: forall (x: eOwnBlock) :: sent x ==> 0 <= x.block.bal && x.block.bal <= x.block.mbal;
}
// What a block says of a ballot was proposed there
pure real(b: tBlock): bool = 0 < b.bal ==> exists (e: eWrite) :: proposal(e) && e.block.bal == b.bal && e.block.inp == b.inp;
Lemma proposals {
    invariant real_write: forall (e: eWrite) :: sent e ==> real(e.block);
    invariant real_at_disk: forall (d: Disk, p: Proc) :: p in d.blocks ==> real(d.blocks[p]);
    invariant real_block: forall (x: eBlock) :: sent x ==> real(x.block);
    invariant real_own: forall (x: eOwnBlock) :: sent x ==> real(x.block);
}
Lemma adopting {
    invariant real_best: forall (p: Proc) :: p is Recovering || p is Preparing ==> real(p.best);
}
// What was written, asked and held was sent, in that life
Lemma sending {
    invariant real_written: forall (w: eWritten) :: sent w && w.second ==>
        exists (e: eWrite) :: proposal(e) && e.block.mbal == w.mbal && e.block.boot == w.boot;
    invariant real_read: forall (r: eRead) :: sent r && r.second ==>
        exists (e: eWrite) :: proposal(e) && e.block.mbal == r.mbal && e.block.boot == r.boot;
    invariant written: forall (p: Proc) :: balloting(p) ==> exists (e: eWrite) :: sent e && e.from == p && e.block == p.block;
    invariant at_disk: forall (d: Disk, p: Proc) :: p in d.blocks ==>
        exists (e: eWrite) :: sent e && e.from == p && e.block == d.blocks[p];
}
// A disk is read once its answers are in
Lemma reading {
    invariant answered: forall (x: eBlock) :: sent x ==>
        exists (r: eRead) :: sent r && r targets x.disk && r.mbal == x.mbal && r.second == x.second && r.boot == x.boot;
    invariant read_first: forall (p: Proc, d: machine) :: p is Preparing && d in p.read ==>
        exists (r: eRead) :: sent r && r targets d && r.mbal == p.block.mbal && !r.second && r.boot == p.boot;
}
Lemma seeing {
    invariant read_all: forall (p: Proc, d: machine) :: balloting(p) && d in p.read ==> d in p.seen && p.seen[d] == procs();
    invariant seen_first: forall (p: Proc, d: machine, q: machine) :: p is Preparing && d in p.seen && q in p.seen[d] ==>
        exists (x: eBlock) :: sent x && x.disk == d && x.of == q && x.mbal == p.block.mbal && !x.second &&
            x.boot == p.boot && (q != p ==> x.block.bal <= p.best.bal);
    invariant seen_second: forall (p: Proc, d: machine, q: machine) :: (p is Accepting || p is Decided) &&
        d in p.seen && q in p.seen[d] ==> asked(d, p.block.mbal, true) && (q != p ==> cleared(d, p.block.mbal, q));
    invariant decided: forall (p: Proc) :: p is Decided ==> isMajority(p.read);
}
// A disk that answers a life has a block of it at least as far, or of a later one
Lemma serving {
    invariant written: forall (w: eWritten, p: Proc) :: sent w && p == owner(w.mbal) ==> p in w.disk.blocks &&
        (w.disk.blocks[p].boot > w.boot || (w.disk.blocks[p].boot == w.boot && w.disk.blocks[p].mbal >= w.mbal));
    invariant asked: forall (r: eRead, d: Disk) :: sent r && r targets d ==> r.from in d.blocks &&
        (d.blocks[r.from].boot > r.boot || (d.blocks[r.from].boot == r.boot && d.blocks[r.from].mbal >= r.mbal));
}

// d answered e's process in phase 1 of e's ballot
pure prepared(d: machine, e: eWrite): bool = exists (r: eRead) :: sent r && r targets d && !r.second &&
    r.mbal == e.block.mbal && r.boot == e.block.boot;
Lemma backing {
    invariant backed: forall (e: eWrite, s: set[machine]) :: proposal(e) && isMajority(s) ==>
        exists (d: Disk) :: d in s && prepared(d, e);
}
// A process that recovers gets past every ballot it proposed in: unique, a ballot has one proposal
Lemma recovery {
    invariant noted: forall (e: eWrite, p: Proc) :: proposal(e) && e.from == p && balloting(p) ==>
        e.block.mbal <= p.block.mbal && (p is Preparing ==> e.block.mbal < p.block.mbal) &&
        (e.block.mbal == p.block.mbal ==> e.block == p.block);
    invariant later: forall (e: eWrite, w: eWrite) :: proposal(e) && sent w && w.from == e.from &&
        e.block.boot < w.block.boot ==> e.block.mbal < w.block.mbal;
    invariant own_mbal: forall (y: eOwnBlock, p: Proc, e: eWrite) :: sent y && y targets p && p is Recovering &&
        y.boot == p.boot && proposal(e) && e.from == p && prepared(y.disk, e) ==> e.block.mbal <= y.block.mbal;
    invariant top: forall (p: Proc, d: machine, e: eWrite) :: p is Recovering && d in p.read && proposal(e) &&
        e.from == p && prepared(d, e) ==> e.block.mbal <= p.top;
}
Lemma unique {
    invariant one: forall (e: eWrite, f: eWrite) :: proposal(e) && proposal(f) && e.block.mbal == f.block.mbal ==>
        e.block == f.block && e.from == f.from;
}
// A proposal stays in its process's blocks, unless the process failed and recovered from disks without it
Lemma one_life {
    invariant mine: forall (e: eWrite, p: Proc) :: proposal(e) && e.from == p && balloting(p) && e.block.boot == p.boot ==>
        e.block.mbal <= p.block.bal;
    invariant same_life: forall (e: eWrite, w: eWrite) :: proposal(e) && sent w && w.from == e.from &&
        e.block.boot == w.block.boot && e.block.mbal < w.block.mbal ==> e.block.mbal <= w.block.bal;
}
Lemma keeping {
    invariant written: forall (w: eWritten, e: eWrite) :: sent w && w.second && proposal(e) && e.block.mbal == w.mbal ==>
        (e.from in w.disk.blocks && e.block.mbal <= w.disk.blocks[e.from].bal) || gone(e);
    invariant at_disk: forall (d: Disk, e: eWrite) :: proposal(e) && asked(d, e.block.mbal, true) ==>
        (e.from in d.blocks && e.block.mbal <= d.blocks[e.from].bal) || gone(e);
    invariant own_bal: forall (y: eOwnBlock, p: Proc, e: eWrite) :: sent y && y targets p && p is Recovering &&
        y.boot == p.boot && proposal(e) && e.from == p && asked(y.disk, e.block.mbal, true) ==>
        e.block.mbal <= y.block.bal || gone(e);
    invariant best: forall (p: Proc, d: machine, e: eWrite) :: p is Recovering && d in p.read && proposal(e) &&
        e.from == p && asked(d, e.block.mbal, true) ==> e.block.mbal <= p.best.bal || gone(e);
}
// And then no majority of them was asked in its phase 2, nor will be
Lemma undoing {
    invariant undone: forall (e: eWrite, s: set[machine]) :: proposal(e) && gone(e) && isMajority(s) ==>
        exists (d: Disk) :: d in s && !asked(d, e.block.mbal, true);
}

// Of two processes that write and then read on a disk, the later one sees the other's block
Lemma order {
    invariant ahead: forall (d: Disk, f: eWrite) :: proposal(f) && prepared(d, f) ==>
        f.from in d.blocks && f.block.mbal <= d.blocks[f.from].mbal;
    invariant seen_or_sees: forall (e: eWrite, x: eBlock, q: Proc) :: proposal(e) && q is Preparing && sent x && !x.second &&
        x.boot == q.boot && x.mbal == q.block.mbal && x.of == e.from && q != e.from && e.block.mbal < x.mbal &&
        cleared(x.disk, e.block.mbal, q) ==> e.block.mbal <= x.block.bal || gone(e);
}
// What a process in phase 1 knows of the proposals below its ballot, and that its own ballot is still free
Lemma ready {
    invariant others: forall (p: Proc, d: machine, e: eWrite) :: p is Preparing && d in p.read && proposal(e) &&
        e.from != p && e.block.mbal < p.block.mbal && cleared(d, e.block.mbal, p) ==>
        e.block.mbal <= p.best.bal || gone(e);
    invariant own: forall (p: Proc, e: eWrite) :: p is Preparing && proposal(e) && e.from == p ==>
        e.block.mbal < p.block.mbal && (e.block.mbal <= p.best.bal || gone(e));
    invariant free: forall (p: Proc, x: eBlock) :: p is Preparing && sent x && x.second ==> x.mbal != p.block.mbal;
}
// d answered p in phase 1 of its ballot now
pure readied(d: machine, p: Proc): bool = exists (r: eRead) :: sent r && r targets d && !r.second &&
    r.mbal == p.block.mbal && r.boot == p.block.boot;
// And so, with a majority read, what it knows of any majority
Lemma outlook {
    invariant meets: forall (p: Proc, s: set[machine]) :: p is Preparing && isMajority(p.read) && isMajority(s) ==>
        exists (d: Disk) :: d in s && d in p.read && readied(d, p);
    invariant below: forall (p: Proc, e: eWrite, s: set[machine]) :: p is Preparing && isMajority(p.read) && proposal(e) &&
        e.block.mbal < p.block.mbal && isMajority(s) ==> gone(e) || e.block.mbal <= p.best.bal ||
        (e.from != p && exists (d: Disk) :: d in s && d in p.read && readied(d, p) && !cleared(d, e.block.mbal, p));
    invariant above: forall (p: Proc, f: eWrite, s: set[machine]) :: p is Preparing && proposal(f) &&
        p.block.mbal < f.block.mbal && isMajority(s) ==>
        f.from != p && exists (d: Disk) :: d in s && prepared(d, f) && !cleared(d, p.block.mbal, f.from);
}
// Another process, in a later ballot, has been to disk d without e's seeing it there
pure blocked(d: machine, e: eWrite): bool = exists (f: eWrite) :: proposal(f) && f.from != e.from &&
    e.block.mbal < f.block.mbal && prepared(d, f) && !cleared(d, e.block.mbal, f.from);
// g is the proposal p's best value is from, of e's ballot or later
pure source(g: eWrite, e: eWrite, p: Proc): bool = proposal(g) && e.block.mbal <= g.block.mbal &&
    g.block.mbal < p.block.mbal && 0 < p.best.bal && g.block.inp == p.best.inp;
Lemma sourcing {
    invariant sourced: forall (p: Proc, e: eWrite) :: p is Preparing && proposal(e) && e.block.mbal <= p.best.bal ==>
        exists (g: eWrite) :: source(g, e, p);
}
// Why f was proposed after e: e can't win, or f's value is that of a proposal from e's ballot on
Lemma grounds {
    invariant adopted: forall (e: eWrite, f: eWrite, s: set[machine]) :: proposal(e) && proposal(f) &&
        e.block.mbal < f.block.mbal && isMajority(s) ==>
        gone(e) || (exists (d: Disk) :: d in s && blocked(d, e)) || (exists (g: eWrite) :: proposal(g) &&
            e.block.mbal <= g.block.mbal && g.block.mbal < f.block.mbal && g.block.inp == f.block.inp);
}
// Once another value is proposed above it, a proposal can't win
Lemma safe_to_propose {
    invariant choosable: forall (e: eWrite, f: eWrite, s: set[machine]) :: proposal(e) && proposal(f) &&
        e.block.mbal < f.block.mbal && e.block.inp != f.block.inp && isMajority(s) ==>
        gone(e) || exists (d: Disk) :: d in s && blocked(d, e);
}
// What ends phase 2: a majority of disks have the proposal, and no block of a ballot as high
pure won(e: eWrite, s: set[machine]): bool = proposal(e) && isMajority(s) && forall (d: Disk) :: d in s ==>
    asked(d, e.block.mbal, true) && forall (q: Proc) :: q != e.from ==> cleared(d, e.block.mbal, q);
// So a winner's value is that of all later proposals
Lemma losing {
    invariant loses: forall (e: eWrite, f: eWrite, s: set[machine]) :: proposal(f) && won(e, s) &&
        e.block.mbal < f.block.mbal ==> e.block.inp == f.block.inp;
}
// HInv6, and so Synod's chosen: any two proposals that won, of processes that may have failed since, are of one value
Theorem Agreement {
    invariant one_chosen: forall (e: eWrite, f: eWrite, s: set[machine], t: set[machine]) :: won(e, s) && won(f, t) ==>
        e.block.inp == f.block.inp;
    invariant decided: forall (p: Proc) :: p is Decided ==>
        exists (e: eWrite) :: won(e, p.read) && e.from == p && e.block == p.block;
}

// MC_HDiskSynod.cfg: INVARIANTS HInv1 HInv2 HInv3 HInv4 HInv6, for 3 processes, 2 disks, 2 ballots each and 2 inputs (TLC
// has no result upstream); here any. HInv1 is P's typing; HInv2 to HInv4, what blocks say of their process, that of two
// on a disk one sees the other, and that a process gets past its old ballots, are the lemmas above, for messages.
Proof MC_HDiskSynod_cfg {
    prove system;
    prove routing using system;
    prove ballots using system, routing;
    prove lives using system, routing;
    prove sending using system, routing, ballots;
    prove proposals, adopting using system, routing, ballots, sending;
    prove reading using system, routing, ballots;
    prove seeing using system, routing, ballots, reading;
    prove serving using system, routing, ballots;
    prove backing using system, routing, ballots, reading;
    prove recovery, unique using system, routing, ballots, lives, sending, serving, backing;
    prove one_life using system, routing, ballots, lives, sending, recovery, unique;
    prove keeping using system, routing, ballots, lives, sending, serving, recovery, unique, one_life;
    prove undoing using system, routing, ballots, lives, sending, unique, one_life, keeping;
    prove order_ahead using system, routing, ballots, lives, reading, sending, serving, recovery, unique;
    prove ready_free using routing, ballots, sending_real_read, reading_answered, recovery_noted, unique;
    prove order_seen_or_sees using routing, ballots, lives, reading_answered, sending_at_disk, serving_asked, keeping_at_disk, ready_free;
    prove ready_others using system_all_procs, routing_write, seeing_read_all, seeing_seen_first, order_seen_or_sees;
    prove ready_own using system, routing, ballots, lives, reading, seeing, sending, recovery, unique, one_life, order;
    prove outlook_meets using system_majorities_meet, reading_read_first, routing_mine;
    prove outlook_below using outlook_meets, ready_others, ready_own;
    prove outlook_above using system_majority_of, backing, ready_own, ready_free;
    prove sourcing using ballots_first, routing_write, adopting;
    prove grounds using ballots, routing_mine, order_ahead, sourcing, outlook_below, outlook_above;
    prove safe_to_propose using ballots, unique, order_ahead, outlook_above, grounds;
    prove losing using routing_write, undoing, safe_to_propose;
    prove Agreement_one_chosen using unique, losing;
    prove Agreement_decided using system_all_procs, sending_written, seeing, routing_mine, ballots_second;
}
