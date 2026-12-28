// Lock.tla as P: an abstract lock and the processes that take it, any number of them (TLA has 2). TLA's shared variable
// lock is the machine Lock: "await lock = 1; lock := 0" is an eAcquire it defers until it is Free, so taking the lock
// stays one atomic step. A process's pc is its P state: l0 and l1 Waiting (asking for the lock is all l0 does), cs
// Critical, l2 the eLeave step. P differs: between the grant and the process hearing of it the lock is Held with nobody
// in the critical section yet.

event eAcquire: (from: Proc);
event eGranted;
event eRelease;
event eLeave; // a process's own step out of the critical section

pure lock(): machine;
init-condition lock() is Lock;

machine Lock {
    start state Free {
        on eAcquire do (m: (from: Proc)) {
            send m.from, eGranted;
            goto Held;
        }
    }
    state Held {
        defer eAcquire;
        on eRelease goto Free;
    }
}

machine Proc {
    start state Idle {
        entry {
            send lock(), eAcquire, (from = this,);
            goto Waiting;
        }
    }
    state Waiting { // l1
        on eGranted do {
            send this, eLeave;
            goto Critical;
        }
    }
    state Critical { // cs, then l2 and round again to l1
        on eLeave do {
            send lock(), eRelease;
            send lock(), eAcquire, (from = this,);
            goto Waiting;
        }
    }
}

// Who has the lock: a process told so, or in its critical section; or nobody, with the release on its way
Lemma routing {
    invariant lock_is_lock: lock() is Lock;
    invariant acquire_from: forall (e: eAcquire) :: sent e ==> e.from is Proc;
    invariant to_lock: forall (e: event, m: machine) :: sent e && e targets m && (e is eAcquire || e is eRelease) ==> m == lock();
    invariant to_proc: forall (e: event, m: machine) :: sent e && e targets m && (e is eGranted || e is eLeave) ==> m is Proc;
}
Theorem Token {
    invariant granted_held: forall (e: eGranted) :: inflight e ==> lock() is Held;
    invariant critical_held: forall (p: Proc) :: p is Critical ==> lock() is Held;
    invariant release_held: forall (e: eRelease) :: inflight e ==> lock() is Held;
    invariant one_grant: forall (e: eGranted, f: eGranted) :: inflight e && inflight f ==> e == f;
    invariant one_release: forall (e: eRelease, f: eRelease) :: inflight e && inflight f ==> e == f;
    invariant grant_or_release: forall (e: eGranted, f: eRelease) :: !(inflight e && inflight f);
    invariant grant_or_critical: forall (e: eGranted, p: Proc) :: !(inflight e && p is Critical);
    invariant release_or_critical: forall (e: eRelease, p: Proc) :: !(inflight e && p is Critical);
}
// LockInv: mutual exclusion, and a process in its critical section means the lock is taken
Theorem LockInv {
    invariant mutex: forall (p: Proc, q: Proc) :: p is Critical && q is Critical ==> p == q;
    invariant held: forall (p: Proc) :: p is Critical ==> lock() is Held;
}

// Lock.cfg: INVARIANTS TypeOK LockInv. TypeOK is P's typing.
Proof Lock_cfg {
    prove routing;
    prove Token, LockInv using routing;
}

// Lock.tla's TLAPS theorems: Typing and MutualExclusion
Proof Lock_proof {
    prove routing;
    prove Token, LockInv using routing;
}
