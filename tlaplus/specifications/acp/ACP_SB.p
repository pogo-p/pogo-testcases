// ACP_SB.tla as P: atomic commitment with a simple broadcast (Babaoglu and Toueg), two-phase commit with crashes. A
// Coordinator asks each Participant for its vote, decides to commit if all vote YES, and tells them. TLA's records are
// the machines: voteSent, alive and the coordinator's request and broadcast are the P states and the events sent;
// decision stays a variable, as a participant may crash after deciding. A broadcast is a series of sends that a crash
// may cut short: told is whom the decision was sent to. Any number of participants, any of which may crash, as may the
// coordinator.
// TLA detects failures "magically", reading whether the other side is alive: here a machine's last act is the timeout
// those waiting for it would have: eNoVote of a participant that hadn't voted, eNoRequest to those never asked.
// P differs: a participant that votes NO aborts in the same step, so TLA's crash between the two isn't here.

enum tDecision { UNDECIDED, COMMIT, ABORT }

event eRequest;
event eVote: (from: Participant, yes: bool);
event eDecision: (what: tDecision);
event eNoVote: (from: Participant); // the coordinator times out on from
event eNoRequest;                   // a participant times out on the coordinator
event eDie;                         // a machine's own
event eDecided: (p: Participant, what: tDecision); // told to specs
event eDied: (who: machine);

pure participants(): set[machine];
pure coordinator(): Coordinator;
pure votesYes(p: Participant): bool;
init-condition forall (m: machine) :: m in participants() == m is Participant;
init-condition coordinator() is Coordinator && forall (c: Coordinator) :: c == coordinator(); // one

machine Coordinator {
    var voted: set[machine];
    var no: bool; // whether one voted NO
    var told: set[machine];

    start state Asking {
        defer eVote, eNoVote;
        entry { // request
            var p: machine;
            var dies: bool;
            dies = $;
            foreach (p in participants())
                invariant forall new (e: event) :: e is eRequest || e is eNoRequest;
                invariant forall new (e: eNoRequest) :: dies;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in participants();
            {
                if (dies && $) {
                    send p, eNoRequest;
                } else {
                    send p, eRequest;
                }
            }
            if (dies) {
                Die();
            }
            if ($) {
                send this, eDie;
            }
            goto Collecting;
        }
    }
    state Collecting {
        on eVote do (m: (from: Participant, yes: bool)) { // getVote
            voted += (m.from);
            no = no || !m.yes;
            if (voted == participants()) { // makeDecision
                if (no) {
                    Broadcast(ABORT);
                }
                Broadcast(COMMIT);
            }
        }
        on eNoVote do { Broadcast(ABORT); } // detectFault
        on eDie do { // now or later
            if ($$) {
                Die();
            }
            send this, eDie;
        }
    }
    state Done { ignore eVote, eNoVote, eDie; }
    state Dead { ignore eVote, eNoVote, eDie; }

    fun Broadcast(what: tDecision) { // coordBroadcast
        var p: machine;
        var dies: bool;
        dies = $;
        foreach (p in participants())
            invariant forall new (e: event) :: e is eDecision;
            invariant forall new (e: eDecision) :: e.what == what;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in participants();
        {
            if (!dies || $) {
                send p, eDecision, (what = what,);
                told += (p);
            }
        }
        if (told != participants()) {
            Die();
        }
        goto Done;
    }
    fun Die() { // coordDie
        announce eDied, (who = this,);
        goto Dead;
    }
}
init-condition coordinator().voted == default(set[machine]) && !coordinator().no;

machine Participant {
    var decision: tDecision;

    start state Start {
        entry {
            if ($) {
                send this, eDie;
            }
        }
        on eRequest do { // sendVote
            send coordinator(), eVote, (from = this, yes = votesYes(this));
            if (!votesYes(this)) { // abortOnVote
                Decide(ABORT);
            }
            goto Voted;
        }
        on eNoRequest do { Decide(ABORT); } // abortOnTimeoutRequest
        on eDecision do (m: (what: tDecision)) { Decide(m.what); } // another's timeout beat its request here
        on eDie do { // now or later
            if ($$) {
                send coordinator(), eNoVote, (from = this,);
                Die();
            }
            send this, eDie;
        }
    }
    state Voted {
        on eDecision do (m: (what: tDecision)) { Decide(m.what); }
        on eDie do {
            if ($$) {
                Die();
            }
            send this, eDie;
        }
    }
    state Decided {
        ignore eRequest, eNoRequest, eDecision;
        on eDie do {
            if ($$) {
                Die();
            }
            send this, eDie;
        }
    }
    state Dead { ignore eRequest, eNoRequest, eDecision; }

    fun Decide(what: tDecision) {
        decision = what;
        announce eDecided, (p = this, what = what);
        goto Decided;
    }
    fun Die() { // parDie
        announce eDied, (who = this,);
        goto Dead;
    }
}
init-condition forall (p: Participant) :: p.decision == UNDECIDED;

Lemma system {
    invariant all_participants: forall (m: machine) :: m in participants() == m is Participant;
    invariant one_coordinator: coordinator() is Coordinator && forall (c: Coordinator) :: c == coordinator();
    invariant to_coordinator: forall (e: event, m: machine) :: sent e && e targets m && (e is eVote || e is eNoVote) ==>
        m == coordinator();
    invariant to_participant: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eRequest || e is eNoRequest || e is eDecision) ==> m is Participant;
    invariant to_mortal: forall (e: eDie, m: machine) :: sent e && e targets m ==> m is Participant || m is Coordinator;
}
// What was voted, and the one decision made of it
Lemma deciding {
    invariant vote_real: forall (e: eVote) :: sent e ==> e.from is Participant && e.yes == votesYes(e.from);
    invariant voted_yes: forall (p: Participant) :: p in coordinator().voted && !coordinator().no ==> votesYes(p);
    invariant voted_no: coordinator().no ==> exists (p: Participant) :: !votesYes(p);
    invariant none_yet: coordinator() is Asking || coordinator() is Collecting ==> forall (e: eDecision) :: !sent e;
    invariant none_asking: coordinator() is Asking ==> forall (e: event) :: e is eRequest || e is eNoRequest ==> !sent e;
    invariant never_asked: forall (e: eNoRequest) :: sent e ==> coordinator() is Dead && forall (f: eDecision) :: !sent f;
    invariant one_decision: forall (e: eDecision, f: eDecision) :: sent e && sent f ==> e.what == f.what;
    invariant a_decision: forall (e: eDecision) :: sent e ==> e.what == COMMIT || e.what == ABORT;
    invariant to_commit: forall (e: eDecision, p: Participant) :: sent e && e.what == COMMIT ==> votesYes(p);
    invariant silent: forall (e: eNoVote) :: sent e ==> e.from is Participant && e.from is Dead;
    invariant to_abort: forall (e: eDecision) :: sent e && e.what == ABORT ==>
        (exists (p: Participant) :: !votesYes(p) || p is Dead);
}
// Why a participant decided as it did. StrongerAC2 and StrongerAC3_1 in ACP_SB.tla
Lemma reasons {
    invariant committed: forall (p: Participant) :: p.decision == COMMIT ==>
        exists (e: eDecision) :: sent e && e.what == COMMIT;
    invariant aborted: forall (p: Participant) :: p.decision == ABORT ==> !votesYes(p) ||
        (exists (e: eDecision) :: sent e && e.what == ABORT) || (exists (e: eNoRequest) :: sent e);
    invariant decided: forall (p: Participant) :: p is Decided ==> p.decision != UNDECIDED;
    invariant undecided: forall (p: Participant) :: p is Start || p is Voted ==> p.decision == UNDECIDED;
}
// Participants that decide reach the same decision
Theorem AC1 {
    invariant ac1: forall (p: Participant, q: Participant) :: !(p.decision == COMMIT && q.decision == ABORT);
}
// If one commits, all voted YES
Theorem AC2 {
    invariant ac2: forall (p: Participant, q: Participant) :: p.decision == COMMIT ==> votesYes(q);
}
// If one aborts, some participant voted NO or crashed, or the coordinator crashed
Theorem AC3_1 {
    invariant ac3_1: forall (p: Participant) :: p.decision == ABORT ==>
        coordinator() is Dead || exists (q: Participant) :: !votesYes(q) || q is Dead;
}

// ACP_SB_TLC.cfg: its PROPERTIES are all commented out, so these are the ones its comments say were checked, for any
// number of participants: AC1 AC2 AC3_1 AC4 StrongerAC2 StrongerAC3_1. AC4, that a decision stands, is that only Start
// and Voted decide, and are left for good; NoRecovery that no state follows Dead; VoteStable is votesYes. Not proved:
// AC3_2 (<>); PTst/ACP_SB.p checks it.
Proof ACP_SB_TLC_cfg {
    prove system;
    prove deciding using system;
    prove reasons using system, deciding;
    prove AC1, AC2, AC3_1 using system, deciding, reasons;
}

// APACP_SB.cfg (Apalache): INVARIANT TypeInv, which is P's typing; routing is in system
Proof APACP_SB_cfg {
    prove system;
}
