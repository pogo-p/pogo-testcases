// nbacc_ray97.tla as P: non-blocking atomic commitment with crashes and an unreliable failure detector (Raynal, 1997).
// A Proc machine sends its vote to everyone; it commits once it has a YES from every process, and aborts at the first NO
// or when its detector suspects that some process crashed. TLA's pc: YES and NO are Start, with votesYes(p), SENT Voted,
// COMMIT Committed, ABORT Aborted, CRASH Crashed. TLA's fd[self], any boolean at any time, is the Detector machine, which
// may send any process a suspicion, true or false; no suspicion is silence. Any number of processes, any of which may
// crash. P differs: a process acts on a vote or a suspicion as it gets it, and one that decided doesn't crash after.

event eVote: (from: Proc, yes: bool);
event eSuspect;                           // the detector's, that some process crashed
event eCrash;                             // a process's own
event eDecided: (p: Proc, commit: bool);  // told to specs
event eCrashed: (p: Proc);

pure procs(): set[machine];
pure votesYes(p: Proc): bool;
init-condition forall (m: machine) :: m in procs() == m is Proc;

machine Proc {
    var yeses: set[machine]; // who voted YES

    start state Start {
        defer eVote, eSuspect;
        entry {
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eVote;
                invariant forall new (e: eVote) :: e.from == this && e.yes == votesYes(this);
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                send p, eVote, (from = this, yes = votesYes(this));
            }
            if ($) {
                send this, eCrash;
            }
            goto Voted;
        }
    }
    state Voted {
        on eVote do (m: (from: Proc, yes: bool)) {
            if (!m.yes) {
                Decide(false);
            }
            yeses += (m.from);
            if (yeses == procs()) {
                Decide(true);
            }
        }
        on eSuspect do { Decide(false); }
        on eCrash do { // now or later
            if ($$) {
                announce eCrashed, (p = this,);
                goto Crashed;
            }
            send this, eCrash;
        }
    }
    state Committed { ignore eVote, eSuspect, eCrash; }
    state Aborted { ignore eVote, eSuspect, eCrash; }
    state Crashed { ignore eVote, eSuspect; }

    fun Decide(commit: bool) {
        announce eDecided, (p = this, commit = commit);
        if (commit) {
            goto Committed;
        }
        goto Aborted;
    }
}
init-condition forall (p: Proc) :: p.yeses == default(set[machine]);

machine Detector {
    start state Watching {
        entry {
            var p: machine;
            foreach (p in procs())
                invariant forall new (e: event) :: e is eSuspect;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
            {
                if ($) {
                    send p, eSuspect;
                }
            }
        }
    }
}

// TypeOK: P's typing, and that a vote is its sender's and counted as such
Theorem TypeOK {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eVote || e is eSuspect || e is eCrash) ==> m is Proc;
    invariant vote_real: forall (e: eVote) :: sent e ==> e.from is Proc && e.yes == votesYes(e.from);
    invariant yeses_real: forall (p: Proc, m: machine) :: m in p.yeses ==> m is Proc;
    invariant yeses_yes: forall (p: Proc, q: Proc) :: q in p.yeses ==> votesYes(q);
}
// Beyond upstream's check: nobody commits if some process votes NO. TLA's Validity means this, but it reads the votes
// off pc, which forgets them, so it isn't an invariant there and no model checks it. Processes may well decide
// differently, as a suspicion can be wrong.
Theorem Validity {
    invariant validity: forall (p: Proc, q: Proc) :: p is Committed ==> votesYes(q);
}

// nbacc_ray97.cfg: INVARIANT TypeOK, for N = 2; here any
Proof nbacc_ray97_cfg {
    prove TypeOK;
    prove Validity using TypeOK;
}
