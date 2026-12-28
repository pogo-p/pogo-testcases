// KeyValueStore.tla (a key-value store with snapshot isolation) as P: a Store machine and transactions (Tx) that
// open on a snapshot of it, add, update and remove keys in their snapshot, then roll back or commit; a commit is
// refused if another one since the transaction opened wrote a key it wrote. P differs: the store is multiversion,
// numbering commits and keeping each key's last writer's number, so that TLA's missed[t] is the set of keys whose
// number is past t's opening; it checks and merges a commit one key a step; a refused commit rolls back, where TLA
// leaves the transaction open to roll back later. A key's absence is TLA's NoVal. Each merged write is announced.

event eOpen: (t: Tx);
event eSnapshot: (db: map[int, int], since: int);
event eRollback: (t: Tx);
event eCommit: (t: Tx, snap: map[int, int], written: set[int]);
event eClosed: (committed: bool);
event eStep; // the next action, or the next key of a commit
event eWrote: (k: int, since: int, n: int); // commit n, of a transaction opened after commit since, writes k

pure nkeys(): int; // keys and values are 0..nkeys()-1 and 0..nvals()-1
pure nvals(): int;
pure store(): Store;
init-condition 1 <= nkeys() && nkeys() <= 100 && 1 <= nvals() && nvals() <= 100;
init-condition store() is Store && forall (s: Store) :: s == store();

machine Store {
    var db: map[int, int];
    var ver: map[int, int];      // the commit that last wrote each key
    var commits: int;
    var open: set[Tx];
    var opened: map[Tx, int];    // the commits before each open transaction
    var who: Tx;                 // the transaction being committed, with its snapshot and writes
    var snap: map[int, int];
    var written: set[int];
    var todo: set[int];

    start state Start {
        defer eOpen;
        entry {
            db = default(map[int, int]);
            ver = default(map[int, int]);
            commits = 0;
            open = default(set[Tx]);
            opened = default(map[Tx, int]);
            who = default(Tx);
            snap = default(map[int, int]);
            written = default(set[int]);
            todo = default(set[int]);
            goto Serving;
        }
    }
    state Serving {
        on eOpen do (m: (t: Tx)) { // OpenTx
            open += (m.t);
            opened[m.t] = commits;
            send m.t, eSnapshot, (db = db, since = commits);
        }
        on eRollback do (m: (t: Tx)) { // RollbackTx
            Close(m.t, false);
        }
        on eCommit do (m: (t: Tx, snap: map[int, int], written: set[int])) { // CloseTx
            who = m.t;
            snap = m.snap;
            written = m.written;
            todo = m.written;
            send this, eStep;
            goto Checking;
        }
    }
    state Checking { // no key written was written since the transaction opened
        defer eOpen, eRollback, eCommit;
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
                    Close(who, false);
                } else {
                    send this, eStep;
                }
            }
        }
    }
    state Merging {
        defer eOpen, eRollback, eCommit;
        on eStep do {
            var k: int;
            if (todo == default(set[int])) {
                Close(who, true);
            } else {
                k = choose(todo);
                todo -= (k);
                announce eWrote, (k = k, since = opened[who], n = commits);
                if (k in snap) {
                    db[k] = snap[k];
                } else {
                    db -= (k);
                }
                ver[k] = commits;
                send this, eStep;
            }
        }
    }

    fun Close(t: Tx, committed: bool) {
        open -= (t);
        opened -= (t);
        send t, eClosed, (committed = committed,);
        goto Serving;
    }
}

machine Tx {
    var snap: map[int, int];
    var written: set[int];

    start state Start {
        entry {
            snap = default(map[int, int]);
            written = default(set[int]);
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eStep do {
            send store(), eOpen, (t = this,);
            goto Opening;
        }
    }
    state Opening {
        on eSnapshot do (m: (db: map[int, int], since: int)) {
            snap = m.db;
            send this, eStep;
            goto Open;
        }
    }
    state Open {
        on eStep do {
            var k: int;
            var v: int;
            if ($) {
                k = choose(nkeys());
                v = choose(nvals());
                if (!(k in snap)) { // Add
                    snap[k] = v;
                } else if ($ || snap[k] == v) { // Remove
                    snap -= (k);
                } else { // Update
                    snap[k] = v;
                }
                written += (k);
                send this, eStep;
            } else if ($) {
                send store(), eRollback, (t = this,);
                goto Closing;
            } else {
                send store(), eCommit, (t = this, snap = snap, written = written);
                goto Closing;
            }
        }
    }
    state Closing {
        on eClosed do {
            snap = default(map[int, int]);
            written = default(set[int]);
            send this, eStep;
            goto Idle;
        }
    }
}

// First committer wins: no commit writes a key that a commit since its transaction opened wrote
spec FirstCommitter observes eWrote {
    var last: map[int, int];
    start state Watching {
        on eWrote do (m: (k: int, since: int, n: int)) {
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
    invariant rollback_to: forall (e: eRollback, m: machine) :: sent e && e targets m ==> m is Store;
    invariant commit_to: forall (e: eCommit, m: machine) :: sent e && e targets m ==> m is Store;
    invariant snapshot_to: forall (e: eSnapshot, m: machine) :: sent e && e targets m ==> m is Tx;
    invariant closed_to: forall (e: eClosed, m: machine) :: sent e && e targets m ==> m is Tx;
    invariant sizes: 1 <= nkeys() && nkeys() <= 100 && 1 <= nvals() && nvals() <= 100;
}
// Before the store starts, transactions have at most asked to open
Lemma boot {
    invariant txs: forall (t: Tx) :: store() is Start ==> t is Start || t is Idle || t is Opening;
    invariant no_snapshot: forall (e: eSnapshot) :: store() is Start ==> !inflight e;
    invariant no_rollback: forall (e: eRollback) :: store() is Start ==> !inflight e;
    invariant no_commit: forall (e: eCommit) :: store() is Start ==> !inflight e;
    invariant no_closed: forall (e: eClosed) :: store() is Start ==> !inflight e;
    invariant no_writes: store() is Start ==> FirstCommitter.last == default(map[int, int]);
}
// One request a transaction at a time: its state says which of its messages is on the way
Lemma requests {
    invariant step_store: forall (e: eStep, s: Store) :: inflight e && e targets s ==> s is Checking || s is Merging;
    invariant step_tx: forall (e: eStep, t: Tx) :: inflight e && e targets t ==> t is Idle || t is Open;
    invariant step_one: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant busy_step: forall (s: Store) :: (s is Checking || s is Merging) ==> exists (e: eStep) :: inflight e &&
        e targets s;
    invariant tx_step: forall (t: Tx) :: (t is Idle || t is Open) ==> exists (e: eStep) :: inflight e && e targets t;
    invariant opening: forall (e: eOpen) :: inflight e ==> e.t is Opening &&
        (store() is Start || !(e.t in store().open));
    invariant snapshot: forall (e: eSnapshot, t: Tx) :: inflight e && e targets t ==> t is Opening &&
        t in store().open && t in store().opened && store().opened[t] == e.since;
    invariant rolling: forall (e: eRollback) :: inflight e ==> e.t is Closing && e.t in store().open;
    invariant committing: forall (e: eCommit) :: inflight e ==> e.t is Closing && e.t in store().open &&
        e.snap == e.t.snap && e.written == e.t.written;
    invariant closed: forall (e: eClosed, t: Tx) :: inflight e && e targets t ==> t is Closing &&
        !(t in store().open);
    invariant busy: forall (s: Store) :: (s is Checking || s is Merging) ==> s.who is Closing && s.who in s.open &&
        s.snap == s.who.snap && s.written == s.who.written;
    invariant opened: forall (s: Store, t: Tx) :: !(s is Start) && t is Open ==> t in s.open;
    invariant open_tx: forall (s: Store, t: Tx) :: !(s is Start) && t in s.open ==> t is Opening || t is Open ||
        t is Closing;
    invariant started: forall (s: Store, t: Tx) :: !(s is Start) ==> t in s.opened == t in s.open;
    invariant waiting: forall (t: Tx) :: t is Opening ==> (exists (e: eOpen) :: inflight e && e.t == t) ||
        exists (e: eSnapshot) :: inflight e && e targets t;
    invariant open_one: forall (e: eOpen, f: eOpen) :: inflight e && inflight f && e.t == f.t ==> e == f;
    invariant open_or_snapshot: forall (e: eOpen, f: eSnapshot) :: inflight e && inflight f ==> !(f targets e.t);
    invariant snapshot_one: forall (e: eSnapshot, f: eSnapshot, t: Tx) :: inflight e && inflight f && e targets t &&
        f targets t ==> e == f;
    invariant closing: forall (t: Tx) :: t is Closing ==> (exists (e: eRollback) :: inflight e && e.t == t) ||
        (exists (e: eCommit) :: inflight e && e.t == t) || ((store() is Checking || store() is Merging) &&
        store().who == t) || exists (e: eClosed) :: inflight e && e targets t;
    invariant rollback_one: forall (e: eRollback, f: eRollback) :: inflight e && inflight f && e.t == f.t ==> e == f;
    invariant commit_one: forall (e: eCommit, f: eCommit) :: inflight e && inflight f && e.t == f.t ==> e == f;
    invariant closed_one: forall (e: eClosed, f: eClosed, t: Tx) :: inflight e && inflight f && e targets t &&
        f targets t ==> e == f;
    invariant rollback_alone: forall (e: eRollback, f: eCommit) :: inflight e && inflight f ==> e.t != f.t;
    invariant rollback_busy: forall (e: eRollback, s: Store) :: inflight e && (s is Checking || s is Merging) ==>
        e.t != s.who;
    invariant commit_busy: forall (e: eCommit, s: Store) :: inflight e && (s is Checking || s is Merging) ==>
        e.t != s.who;
}
// Commit numbers: each key's and each opening's are at most the last commit's, a merging one's past every opening
Lemma versions {
    invariant commits: forall (s: Store) :: !(s is Start) ==> 0 <= s.commits;
    invariant counted: forall (s: Store, k: int) :: !(s is Start) && k in s.ver ==> 1 <= s.ver[k] &&
        s.ver[k] <= s.commits;
    invariant starts: forall (s: Store, t: Tx) :: !(s is Start) && t in s.opened ==> 0 <= s.opened[t] &&
        s.opened[t] <= s.commits && (s is Merging ==> s.opened[t] < s.commits);
    invariant snapshot_start: forall (e: eSnapshot) :: inflight e ==> 0 <= e.since;
    invariant checking: forall (s: Store, k: int) :: s is Checking ==> (k in s.todo ==> k in s.written) &&
        (k in s.written && !(k in s.todo) ==> !(k in s.ver) || s.ver[k] <= s.opened[s.who]);
    invariant merging: forall (s: Store, k: int) :: s is Merging ==> (k in s.todo ==> k in s.written &&
        (!(k in s.ver) || s.ver[k] <= s.opened[s.who]));
    invariant last: !(store() is Start) ==> FirstCommitter.last == store().ver;
}
// TxLifecycle: an open transaction's snapshot differs from the store only where it wrote or a later commit did; a
// closed one has no snapshot, writes or opening
Theorem TxLifecycle {
    invariant lifecycle: forall (s: Store, t: Tx, k: int) :: t in s.open && (t is Open || t is Closing) &&
        !(k in t.written) && ((k in s.db) != (k in t.snap) || (k in s.db && s.db[k] != t.snap[k])) ==>
        k in s.ver && s.ver[k] > s.opened[t];
    invariant fresh: forall (s: Store, e: eSnapshot, t: Tx, k: int) :: inflight e && e targets t &&
        ((k in s.db) != (k in e.db) || (k in s.db && s.db[k] != e.db[k])) ==>
        k in s.ver && s.ver[k] > e.since;
    invariant closed_tx: forall (t: Tx) :: (t is Idle || t is Opening) ==> t.snap == default(map[int, int]) &&
        t.written == default(set[int]) && (t is Idle && !(store() is Start) ==> !(t in store().open));
    invariant opening_empty: forall (t: Tx) :: t is Opening ==> t.written == default(set[int]);
}

// MCKVSSafety{Small,Medium,Large}.cfg: INVARIANTS TypeInvariant and TxLifecycle, for 2 or 3 keys, values and
// transactions; the proof is for any number. FirstCommitter, which TLA doesn't check, is proved too.
Proof MCKVSSafetySmall_cfg {
    prove setup, boot, requests, versions, TxLifecycle;
}
Proof MCKVSSafetyMedium_cfg {
    prove setup, boot, requests, versions, TxLifecycle;
}
Proof MCKVSSafetyLarge_cfg {
    prove setup, boot, requests, versions, TxLifecycle;
}
// KeyValueStore_proof.tla: THEOREM Spec => [](TypeInvariant /\ TxLifecycle)
Proof KeyValueStore_proof {
    prove setup, boot, requests, versions, TxLifecycle;
}
