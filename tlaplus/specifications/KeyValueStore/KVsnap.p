// KVsnap.tla (PlusCal: a key-value store with snapshot isolation, each transaction once) as P: KeyValueStore.p's
// multiversion Store, and transactions (Tx) that open on a snapshot, pick some keys to read and some to write, read
// them in the snapshot, and commit their own name at the others; a commit is refused if another one since the
// transaction opened wrote a key it writes. P differs: a transaction picks its keys one key a step, announces its
// reads, and sends the keys it writes, not its snapshot; the store checks and merges a commit one key a step and
// announces each write; a refused transaction leaves the store's open set, where TLA leaves it there. A key's
// absence is TLA's NoVal.

event eOpen: (t: Tx);
event eSnapshot: (db: map[int, Tx], since: int);
event eCommit: (t: Tx, written: set[int]); // t writes its name at each key written
event eClosed: (committed: bool);
event eStep; // the next key a transaction picks, or the next key of a commit
event eRead: (t: Tx, k: int, v: Tx, since: int); // t, opened after commit since, read v (null: NoVal) at k
event eWrote: (k: int, w: Tx, since: int, n: int); // commit n, of w opened after commit since, writes k
event eDone: (t: Tx);

pure nkeys(): int; // keys are 0..nkeys()-1
pure store(): Store;
init-condition 1 <= nkeys() && nkeys() <= 100;
init-condition store() is Store && forall (s: Store) :: s == store();

machine Store {
    var db: map[int, Tx];
    var ver: map[int, int];      // the commit that last wrote each key
    var commits: int;
    var open: set[Tx];
    var opened: map[Tx, int];    // the commits before each open transaction
    var who: Tx;                 // the transaction being committed, and its writes
    var written: set[int];
    var todo: set[int];

    start state Start {
        defer eOpen;
        entry {
            db = default(map[int, Tx]);
            ver = default(map[int, int]);
            commits = 0;
            open = default(set[Tx]);
            opened = default(map[Tx, int]);
            who = default(Tx);
            written = default(set[int]);
            todo = default(set[int]);
            goto Serving;
        }
    }
    state Serving {
        on eOpen do (m: (t: Tx)) { // START
            open += (m.t);
            opened[m.t] = commits;
            send m.t, eSnapshot, (db = db, since = commits);
        }
        on eCommit do (m: (t: Tx, written: set[int])) { // COMMIT
            who = m.t;
            written = m.written;
            todo = m.written;
            send this, eStep;
            goto Checking;
        }
    }
    state Checking { // missed[self] \intersect write_keys = {}
        defer eOpen, eCommit;
        on eStep do {
            var k: int;
            if (todo == default(set[int])) {
                todo = written;
                commits = commits + 1;
                send this, eStep;
                goto Merging;
            } else {
                k = choose(todo);
                todo -= (k);
                if (k in ver && ver[k] > opened[who]) {
                    Close(false);
                } else {
                    send this, eStep;
                }
            }
        }
    }
    state Merging {
        defer eOpen, eCommit;
        on eStep do {
            var k: int;
            if (todo == default(set[int])) {
                Close(true);
            } else {
                k = choose(todo);
                todo -= (k);
                announce eWrote, (k = k, w = who, since = opened[who], n = commits);
                db[k] = who;
                ver[k] = commits;
                send this, eStep;
            }
        }
    }

    fun Close(committed: bool) {
        open -= (who);
        opened -= (who);
        send who, eClosed, (committed = committed,);
        goto Serving;
    }
}

machine Tx {
    var snap: map[int, Tx];
    var since: int;
    var next: int;         // the next key to pick or not
    var reads: set[int];
    var written: set[int];

    start state Start {
        entry {
            snap = default(map[int, Tx]);
            since = 0;
            next = 0;
            reads = default(set[int]);
            written = default(set[int]);
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eStep do { // START
            send store(), eOpen, (t = this,);
            goto Opening;
        }
    }
    state Opening {
        on eSnapshot do (m: (db: map[int, Tx], since: int)) {
            snap = m.db;
            since = m.since;
            send this, eStep;
            goto Picking;
        }
    }
    state Picking { // read_keys and write_keys, each a nonempty set of keys
        on eStep do {
            var k: int;
            if (next < nkeys()) {
                if ($) {
                    reads += (next);
                }
                if ($) {
                    written += (next);
                }
                next = next + 1;
                send this, eStep;
                return;
            }
            if (reads == default(set[int])) {
                reads += (choose(nkeys()));
            }
            if (written == default(set[int])) {
                written += (choose(nkeys()));
            }
            send this, eStep;
            goto Reading;
        }
    }
    state Reading { // READ, a key a step
        on eStep do {
            var k: int;
            if (reads == default(set[int])) {
                send store(), eCommit, (t = this, written = written); // UPDATE, COMMIT
                goto Committing;
            } else {
                k = choose(reads);
                reads -= (k);
                if (k in snap) {
                    announce eRead, (t = this, k = k, v = snap[k], since = since);
                } else {
                    announce eRead, (t = this, k = k, v = default(Tx), since = since);
                }
                send this, eStep;
            }
        }
    }
    state Committing {
        on eClosed do {
            announce eDone, (t = this,);
            goto Done;
        }
    }
    state Done {
    }
}

// First committer wins: no commit writes a key that a commit since its transaction opened wrote
spec FirstCommitter observes eWrote {
    var last: map[int, int];
    start state Watching {
        on eWrote do (m: (k: int, w: Tx, since: int, n: int)) {
            assert !(m.k in last) || last[m.k] <= m.since, "a write-write conflict committed";
            last[m.k] = m.n;
        }
    }
}
init-condition FirstCommitter.last == default(map[int, int]);

Lemma setup {
    invariant one_store: store() is Store && forall (s: Store) :: s == store();
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Store || m is Tx;
    invariant open_to: forall (e: eOpen, m: machine) :: sent e && e targets m ==> m is Store;
    invariant commit_to: forall (e: eCommit, m: machine) :: sent e && e targets m ==> m is Store;
    invariant snapshot_to: forall (e: eSnapshot, m: machine) :: sent e && e targets m ==> m is Tx;
    invariant closed_to: forall (e: eClosed, m: machine) :: sent e && e targets m ==> m is Tx;
    invariant sizes: 1 <= nkeys() && nkeys() <= 100;
}
// Before the store starts, transactions have at most asked to open
Lemma boot {
    invariant txs: forall (t: Tx) :: store() is Start ==> t is Start || t is Idle || t is Opening;
    invariant no_snapshot: forall (e: eSnapshot) :: store() is Start ==> !inflight e;
    invariant no_commit: forall (e: eCommit) :: store() is Start ==> !inflight e;
    invariant no_closed: forall (e: eClosed) :: store() is Start ==> !inflight e;
    invariant no_writes: store() is Start ==> FirstCommitter.last == default(map[int, int]);
}
// One request a transaction at a time: its state says which of its messages is on the way
Lemma requests {
    invariant step_store: forall (e: eStep, s: Store) :: inflight e && e targets s ==> s is Checking || s is Merging;
    invariant step_tx: forall (e: eStep, t: Tx) :: inflight e && e targets t ==> t is Idle || t is Picking ||
        t is Reading;
    invariant step_one: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant busy_step: forall (s: Store) :: (s is Checking || s is Merging) ==> exists (e: eStep) :: inflight e &&
        e targets s;
    invariant tx_step: forall (t: Tx) :: t is Idle || t is Picking || t is Reading ==> exists (e: eStep) ::
        inflight e && e targets t;
    invariant opening: forall (e: eOpen) :: inflight e ==> e.t is Opening &&
        (store() is Start || !(e.t in store().open));
    invariant snapshot: forall (e: eSnapshot, t: Tx) :: inflight e && e targets t ==> t is Opening &&
        t in store().open && t in store().opened && store().opened[t] == e.since;
    invariant committing: forall (e: eCommit) :: inflight e ==> e.t is Committing && e.t in store().open &&
        e.written == e.t.written;
    invariant closed: forall (e: eClosed, t: Tx) :: inflight e && e targets t ==> t is Committing &&
        !(t in store().open);
    invariant busy: forall (s: Store) :: (s is Checking || s is Merging) ==> s.who is Committing &&
        s.who in s.open && s.written == s.who.written;
    invariant opened: forall (s: Store, t: Tx) :: !(s is Start) && (t is Picking || t is Reading) ==>
        t in s.open && s.opened[t] == t.since;
    invariant open_tx: forall (s: Store, t: Tx) :: !(s is Start) && t in s.open ==> t is Opening || t is Picking ||
        t is Reading || t is Committing;
    invariant started: forall (s: Store, t: Tx) :: !(s is Start) ==> t in s.opened == t in s.open;
    invariant waiting: forall (t: Tx) :: t is Opening ==> (exists (e: eOpen) :: inflight e && e.t == t) ||
        exists (e: eSnapshot) :: inflight e && e targets t;
    invariant open_one: forall (e: eOpen, f: eOpen) :: inflight e && inflight f && e.t == f.t ==> e == f;
    invariant open_or_snapshot: forall (e: eOpen, f: eSnapshot) :: inflight e && inflight f ==> !(f targets e.t);
    invariant snapshot_one: forall (e: eSnapshot, f: eSnapshot, t: Tx) :: inflight e && inflight f && e targets t &&
        f targets t ==> e == f;
    invariant closing: forall (t: Tx) :: t is Committing ==> (exists (e: eCommit) :: inflight e && e.t == t) ||
        ((store() is Checking || store() is Merging) && store().who == t) ||
        exists (e: eClosed) :: inflight e && e targets t;
    invariant commit_one: forall (e: eCommit, f: eCommit) :: inflight e && inflight f && e.t == f.t ==> e == f;
    invariant closed_one: forall (e: eClosed, f: eClosed, t: Tx) :: inflight e && inflight f && e targets t &&
        f targets t ==> e == f;
    invariant commit_busy: forall (e: eCommit, s: Store) :: inflight e && (s is Checking || s is Merging) ==>
        e.t != s.who;
}
// Commit numbers: each key's and each opening's are at most the last commit's, a merging one's past every opening
Lemma versions {
    invariant commits: forall (s: Store) :: !(s is Start) ==> 0 <= s.commits;
    invariant counted: forall (s: Store, k: int) :: !(s is Start) && k in s.ver ==> 1 <= s.ver[k] &&
        s.ver[k] <= s.commits;
    invariant written: forall (s: Store, k: int) :: !(s is Start) ==> (k in s.ver) == (k in s.db);
    invariant starts: forall (s: Store, t: Tx) :: !(s is Start) && t in s.opened ==> 0 <= s.opened[t] &&
        s.opened[t] <= s.commits && (s is Merging ==> s.opened[t] < s.commits);
    invariant snapshot_start: forall (e: eSnapshot) :: inflight e ==> 0 <= e.since;
    invariant checking: forall (s: Store, k: int) :: s is Checking ==> (k in s.todo ==> k in s.written) &&
        (k in s.written && !(k in s.todo) ==> !(k in s.ver) || s.ver[k] <= s.opened[s.who]);
    invariant merging: forall (s: Store, k: int) :: s is Merging ==> (k in s.todo ==> k in s.written &&
        (!(k in s.ver) || s.ver[k] <= s.opened[s.who]));
    invariant last: !(store() is Start) ==> FirstCommitter.last == store().ver;
}
// The reads' half of SnapshotIsolation: until it commits, a transaction's snapshot is the store as of its opening:
// it differs from the store only where a later commit wrote
Theorem Snapshots {
    invariant reading: forall (s: Store, t: Tx, k: int) :: (t is Picking || t is Reading) &&
        ((k in s.db) != (k in t.snap) || (k in s.db && s.db[k] != t.snap[k])) ==> k in s.ver && s.ver[k] > t.since;
    invariant fresh: forall (s: Store, e: eSnapshot, t: Tx, k: int) :: inflight e && e targets t &&
        ((k in s.db) != (k in e.db) || (k in s.db && s.db[k] != e.db[k])) ==>
        k in s.ver && s.ver[k] > e.since;
}

// MCKVsnap.cfg: INVARIANTS TypeOK and SnapshotIsolation, PROPERTY Termination, for 2 keys and 3 transactions; the
// proof is for any number. SnapshotIsolation is ClientCentric's: an order of the transactions in which each reads a
// state of the store that comes before it and no transaction between that state and it wrote a key it writes. The
// proof has the store's commit order: FirstCommitter (no write between) and Snapshots (reads of the state at the
// opening). Not proved: Termination (every transaction ends); PTst checks it, and SnapshotIsolation as a whole.
Proof MCKVsnap_cfg {
    prove setup, boot, requests, versions, Snapshots;
}
