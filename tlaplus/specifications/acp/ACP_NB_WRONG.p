// ACP_NB_WRONG_TLC.tla as P: ACP_NB.p with its mistake: a Participant that hears the decision decides first and forwards
// it after, so it may crash in between, having decided to commit, and the others time out and abort. It fails, as
// upstream; only that order is changed, and the proof is cut to what doesn't hang on it.
// verify: machines=4 depth=15 explore=1000000 search-timeout=30

enum tDecision { UNDECIDED, COMMIT, ABORT }

event eRequest;
event eVote: (from: Participant, yes: bool);
event eDecision: (from: machine, what: tDecision); // the coordinator's, or forwarded
event eNoVote: (from: Participant);                // the coordinator times out on from
event eTimeout;                                    // a participant times out on the decision
event eDie;                                        // a machine's own
event eDied: (who: machine, told: set[machine]);
event eDecided: (p: Participant, what: tDecision); // told to specs

pure participants(): set[machine];
pure coordinator(): Coordinator;
pure timer(): Timer;
pure votesYes(p: Participant): bool;
init-condition forall (m: machine) :: m in participants() == m is Participant;
init-condition coordinator() is Coordinator && forall (c: Coordinator) :: c == coordinator(); // one
init-condition timer() is Timer && forall (t: Timer) :: t == timer();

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
                invariant forall new (e: event) :: e is eRequest;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in participants();
            {
                if (!dies || $) {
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
            invariant forall new (e: eDecision) :: e.from == this && e.what == what;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in participants();
        {
            if (!dies || $) {
                send p, eDecision, (from = this, what = what);
                told += (p);
            }
        }
        if (told != participants()) {
            Die();
        }
        goto Done;
    }
    fun Die() { // coordDie
        send timer(), eDied, (who = this, told = told);
        goto Dead;
    }
}
init-condition coordinator().voted == default(set[machine]) && !coordinator().no &&
    coordinator().told == default(set[machine]);

machine Participant {
    var decision: tDecision;
    var told: set[machine]; // itself too, once it heard the decision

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
        on eDecision do (m: (from: machine, what: tDecision)) { // another's timeout beat its request here
            decision = m.what;
            announce eDecided, (p = this, what = m.what);
            Forward(m.what);
            goto Decided;
        }
        on eTimeout do { Decide(ABORT); }
        on eDie do { // now or later
            if ($$) {
                send coordinator(), eNoVote, (from = this,);
                Die();
            }
            send this, eDie;
        }
    }
    state Voted {
        on eDecision do (m: (from: machine, what: tDecision)) {
            decision = m.what;
            announce eDecided, (p = this, what = m.what);
            Forward(m.what);
            goto Decided;
        }
        on eTimeout do { Decide(ABORT); } // abortOnTimeout
        on eDie do {
            if ($$) {
                Die();
            }
            send this, eDie;
        }
    }
    state Decided {
        on eDecision do (m: (from: machine, what: tDecision)) { // it aborted on its own vote, and others may wait for it
            if (!(this in told)) {
                Forward(m.what);
            }
        }
        ignore eRequest, eTimeout;
        on eDie do {
            if ($$) {
                Die();
            }
            send this, eDie;
        }
    }
    state Dead { ignore eRequest, eDecision, eTimeout, eDie; }

    fun Forward(what: tDecision) { // forward, or a crash on the way
        var p: machine;
        var dies: bool;
        dies = $;
        told += (this);
        foreach (p in participants())
            invariant forall new (e: event) :: e is eDecision;
            invariant forall new (e: eDecision) :: e.from == this && e.what == what;
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in participants();
        {
            if (p != this && (!dies || $)) {
                send p, eDecision, (from = this, what = what);
                told += (p);
            }
        }
        if (told != participants()) {
            Die();
        }
    }
    fun Decide(what: tDecision) {
        decision = what;
        announce eDecided, (p = this, what = what);
        goto Decided;
    }
    fun Die() { // parDie
        send timer(), eDied, (who = this, told = told);
        goto Dead;
    }
}
init-condition forall (p: Participant) :: p.decision == UNDECIDED && p.told == default(set[machine]);

machine Timer {
    var dead: set[machine];
    var told: set[machine]; // whom the dead told

    start state Watching {
        on eDied do (m: (who: machine, told: set[machine])) {
            var p: machine;
            var asked: set[machine];
            var known: bool; // whether one who lives was told
            foreach (p in participants())
            {
                if (p in m.told) {
                    told += (p);
                }
                if (p in told && p != m.who && !(p in dead)) {
                    known = true;
                }
                asked += (p);
            }
            if (asked != participants()) { // never: it tells the proof the loop asked of them all
                return;
            }
            dead += (m.who);
            if (known || !(coordinator() in dead)) {
                return;
            }
            foreach (p in participants())
                invariant forall new (e: event) :: e is eTimeout;
                invariant forall new (e: event) :: forall (n: machine) :: e targets n ==> n in participants();
            {
                send p, eTimeout;
            }
            goto TimedOut;
        }
    }
    state TimedOut { ignore eDied; }
}
init-condition timer().dead == default(set[machine]) && timer().told == default(set[machine]);

Lemma system {
    invariant all_participants: forall (m: machine) :: m in participants() == m is Participant;
    invariant one_coordinator: coordinator() is Coordinator && forall (c: Coordinator) :: c == coordinator();
    invariant one_timer: timer() is Timer && forall (t: Timer) :: t == timer();
    invariant to_coordinator: forall (e: event, m: machine) :: sent e && e targets m && (e is eVote || e is eNoVote) ==>
        m == coordinator();
    invariant to_participant: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eRequest || e is eTimeout || e is eDecision) ==> m is Participant;
    invariant to_timer: forall (e: eDied, m: machine) :: sent e && e targets m ==> m == timer();
    invariant to_mortal: forall (e: eDie, m: machine) :: sent e && e targets m ==> m is Participant || m is Coordinator;
}
// What was voted, and the one decision made of it
Lemma deciding {
    invariant vote_real: forall (e: eVote) :: sent e ==> e.from is Participant && e.yes == votesYes(e.from);
    invariant voted_yes: forall (p: Participant) :: p in coordinator().voted && !coordinator().no ==> votesYes(p);
    invariant voted_no: coordinator().no ==> exists (p: Participant) :: !votesYes(p);
    invariant none_yet: coordinator() is Asking || coordinator() is Collecting ==> forall (e: eDecision) :: !sent e;
    invariant one_decision: forall (e: eDecision, f: eDecision) :: sent e && sent f ==> e.what == f.what;
    invariant a_decision: forall (e: eDecision) :: sent e ==> e.what == COMMIT || e.what == ABORT;
    invariant to_commit: forall (e: eDecision, p: Participant) :: sent e && e.what == COMMIT ==> votesYes(p);
    invariant silent: forall (e: eNoVote) :: sent e ==> e.from is Participant && e.from is Dead;
    invariant to_abort: forall (e: eDecision) :: sent e && e.what == ABORT ==>
        (exists (p: Participant) :: !votesYes(p) || p is Dead);
}
// Participants that decide reach the same decision
Theorem AC1 {
    invariant ac1: forall (p: Participant, q: Participant) :: !(p.decision == COMMIT && q.decision == ABORT);
}

// ACP_NB_WRONG_TLC.cfg: PROPERTY AC1, for 2 participants, which fails
Proof ACP_NB_WRONG_TLC_cfg {
    prove system;
    prove deciding using system;
    prove AC1 using system, deciding;
}
