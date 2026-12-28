// nbacg_guer01.tla as P: non-blocking atomic commitment with a failure detector (Guerraoui, 2001). A Proc machine whose
// detector reports a failure before it votes aborts, its vote unsent; otherwise it sends its vote to everyone, commits
// once it has a YES from every process, and aborts at the first NO. TLA's pc: YES and NO are Start, with votesYes(p),
// SENT Voted, COMMIT Committed, ABORT Aborted, BYZ Crashed; someFail[i], fixed from the start, is suspects(p). TLA's
// counters of votes sent and received are the eVote events and the set of processes a YES came from. Any number of
// processes, any of which may crash.
// P differs: a process that crashes before its vote is out leaves it with any of the others, where TLA adds a vote
// anyone may receive, even of a process that suspects a failure; and one that decided doesn't crash after.

event eVote: (from: Proc, yes: bool);
event eCrash;                             // a process's own
event eDecided: (p: Proc, commit: bool);  // told to specs
event eCrashed: (p: Proc);

pure procs(): set[machine];
pure votesYes(p: Proc): bool;
pure suspects(p: Proc): bool; // p's detector reports a failure
init-condition forall (m: machine) :: m in procs() == m is Proc;

machine Proc {
    var yeses: set[machine]; // who voted YES

    start state Start {
        defer eVote;
        entry {
            if (suspects(this)) { // AbortNoYes
                Decide(false);
            }
            if ($) {
                Vote(true);
                announce eCrashed, (p = this,);
                goto Crashed;
            }
            Vote(false);
            if ($) {
                send this, eCrash;
            }
            goto Voted;
        }
    }
    state Voted {
        on eVote do (m: (from: Proc, yes: bool)) {
            if (!m.yes) { // AbortSent
                Decide(false);
            }
            yeses += (m.from);
            if (yeses == procs()) { // Commit
                Decide(true);
            }
        }
        on eCrash do { // now or later
            if ($$) {
                announce eCrashed, (p = this,);
                goto Crashed;
            }
            send this, eCrash;
        }
    }
    state Committed { ignore eVote, eCrash; }
    state Aborted { ignore eVote, eCrash; }
    state Crashed { ignore eVote; }

    // SendYes, SendNo. partly: crashing on the way, the vote reaches any of the processes
    fun Vote(partly: bool) {
        var p: machine;
        foreach (p in procs())
            invariant forall new (e: event) :: e is eVote;
            invariant forall new (e: eVote) :: e.from == this && e.yes == votesYes(this);
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in procs();
        {
            if (!partly || $) {
                send p, eVote, (from = this, yes = votesYes(this));
            }
        }
    }
    fun Decide(commit: bool) {
        announce eDecided, (p = this, commit = commit);
        if (commit) {
            goto Committed;
        }
        goto Aborted;
    }
}
init-condition forall (p: Proc) :: p.yeses == default(set[machine]);

// TypeOK: P's typing, and that a vote is its sender's, who suspected nothing, and counted as such
Theorem TypeOK {
    invariant all_procs: forall (m: machine) :: m in procs() == m is Proc;
    invariant to_procs: forall (e: event, m: machine) :: sent e && e targets m && (e is eVote || e is eCrash) ==> m is Proc;
    invariant vote_real: forall (e: eVote) :: sent e ==>
        e.from is Proc && e.yes == votesYes(e.from) && !suspects(e.from);
    invariant yeses_real: forall (p: Proc, m: machine) :: m in p.yeses ==> m is Proc;
    invariant yeses_yes: forall (p: Proc, q: Proc) :: q in p.yeses ==> votesYes(q) && !suspects(q);
}
// Why processes decide as they do: to commit, every process voted YES; to abort, one voted NO or suspected a failure
Lemma reasons {
    invariant commit: forall (p: Proc, q: Proc) :: p is Committed ==> votesYes(q) && !suspects(q);
    invariant abort: forall (p: Proc) :: p is Aborted ==> exists (q: Proc) :: !votesYes(q) || suspects(q);
}
// AgrrLtl: no process commits while another aborts
Theorem Agrr {
    invariant agrr: forall (p: Proc, q: Proc) :: !(p is Committed && q is Aborted);
}
// AbortValidityLtl: if some process votes NO, none commits
Theorem AbortValidity {
    invariant abort_validity: (exists (q: Proc) :: !votesYes(q)) ==> forall (p: Proc) :: !(p is Committed);
}
// CommitValidityLtl: if all vote YES and none suspects a failure, none aborts
Theorem CommitValidity {
    invariant commit_validity: (forall (q: Proc) :: votesYes(q) && !suspects(q)) ==> forall (p: Proc) :: !(p is Aborted);
}

// nbacg_guer01.cfg: INVARIANT TypeOK, PROPERTIES AgrrLtl AbortValidityLtl CommitValidityLtl TerminationLtl, for N = 3;
// here any. Not proved: TerminationLtl (<>); PTst/nbacg_guer01.p checks it.
Proof nbacg_guer01_cfg {
    prove TypeOK;
    prove reasons using TypeOK;
    prove Agrr, AbortValidity, CommitValidity using reasons;
}

// APnbacg_guer01.cfg (Apalache): INVARIANT TypeOK
Proof APnbacg_guer01_cfg {
    prove TypeOK;
}
