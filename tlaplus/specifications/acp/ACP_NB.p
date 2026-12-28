// ACP_NB.tla as P: ACP_SB.p made non-blocking. A Participant that hears the decision, from the Coordinator or from
// another participant, first forwards it to all the others and only then decides, so that once one has decided, all that
// live will. told is whom a machine sent the decision to; a crash may cut that short, and then it hasn't decided.
// TLA's abortOnTimeout reads all the records: the coordinator is dead and told no one who lives, nor did any of the dead.
// Here that is a machine, the Timer: a machine's last act is to tell it whom it had told, and once the decision is lost
// the Timer has every participant time out. It stands for the bounds on delays that the paper's timeouts count on.
// TLA's abortOnTimeoutRequest is a case of it. As in ACP_SB.p, eNoVote is the coordinator's timeout on a participant, and
// a participant that votes NO aborts in the same step. Any number of participants; any machine but the Timer may crash.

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
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in told;
            invariant forall (m: machine) :: m in told ==> m in participants();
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
            Forward(m.what);
            Decide(m.what);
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
            Forward(m.what);
            Decide(m.what);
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
            invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in told;
            invariant forall (m: machine) :: m in told ==> m in participants();
            invariant forall (m: machine) :: m in told && m != this ==>
                exists (e: eDecision) :: sent e && e.from == this && e targets m;
            invariant this in told;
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
            var before: set[machine]; // for the proof
            var known: bool; // whether one who lives was told
            before = told;
            foreach (p in participants())
                invariant forall (q: machine) :: q in before ==> q in told;
                invariant forall (q: machine) :: q in asked && q in m.told ==> q in told;
                invariant forall (q: machine) :: q in asked && q in told && q != m.who && !(q in dead) ==> known;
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
// told is whom a machine sent the decision to, and the Timer knows it of the dead it heard of
Lemma telling {
    invariant untold: forall (p: Participant) :: p is Start || p is Voted ==> p.told == default(set[machine]);
    invariant told_by: forall (e: eDecision, m: machine) :: sent e && e targets m ==>
        (e.from == coordinator() && m in coordinator().told) ||
        (e.from is Participant && forall (p: Participant) :: p == e.from ==> m in p.told);
    invariant told_sent: forall (p: Participant, m: machine) :: m in p.told && m != p ==>
        exists (e: eDecision) :: sent e && e.from == p && e targets m;
    invariant told_after: forall (p: Participant, m: machine) :: m in p.told ==>
        p in p.told && m is Participant && exists (e: eDecision) :: sent e && e targets p;
    invariant last_words: forall (d: eDied) :: sent d ==>
        (d.who == coordinator() && coordinator() is Dead && d.told == coordinator().told) ||
        (d.who is Participant && forall (p: Participant) :: p == d.who ==> p is Dead && d.told == p.told);
    invariant dead_coordinator: coordinator() in timer().dead ==> coordinator() is Dead &&
        forall (m: machine) :: m in coordinator().told ==> m in timer().told;
    invariant dead: forall (p: Participant, m: machine) :: p in timer().dead ==> p is Dead &&
        (m in p.told ==> m in timer().told);
    invariant to_participants: forall (m: machine) :: m in coordinator().told ==> m is Participant;
}
// The decision reached no one outside a set that holds whom the coordinator told, and whom each of its own told
Lemma spreading {
    invariant closed: forall (s: set[machine], e: eDecision, m: machine) ::
        (forall (n: machine) :: n in coordinator().told ==> n in s) &&
        (forall (p: Participant, n: machine) :: p in s && n in p.told ==> n in s) &&
        sent e && e targets m ==> m in s;
}
// Once the Timer has run out, only the dead ever heard the decision
Lemma lost {
    invariant timeout: forall (e: eTimeout) :: sent e ==> timer() is TimedOut;
    invariant over: timer() is TimedOut ==> coordinator() in timer().dead &&
        forall (p: Participant) :: p in timer().told ==> p in timer().dead;
    invariant heard: forall (e: eDecision, m: machine) :: timer() is TimedOut && sent e && e targets m ==> m in timer().dead;
}
// Why a participant decided as it did. Its own abort on a timeout is of one that lived when the Timer ran out
Lemma reasons {
    invariant committed: forall (p: Participant, m: machine) :: p.decision == COMMIT ==>
        (m in participants() ==> m in p.told) && exists (e: eDecision) :: sent e && e.what == COMMIT && e targets p;
    invariant aborted: forall (p: Participant) :: p.decision == ABORT ==> !votesYes(p) ||
        (exists (e: eDecision) :: sent e && e.what == ABORT) || (timer() is TimedOut && !(p in timer().dead));
    invariant undecided: forall (p: Participant) :: p is Start || p is Voted ==> p.decision == UNDECIDED;
    invariant decided: forall (p: Participant) :: p is Decided ==> p.decision != UNDECIDED;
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

// ACP_NB_TLC.cfg: PROPERTIES AC1 AC2 AC3_1 AC4_alt AC3_2 AC5, for 3 participants; here any. AC4_alt, that a decision
// stands, is that only Start and Voted decide, and are left for good. Not proved: AC3_2 and AC5 (<>); PTst/ACP_NB.p
// checks them.
Proof ACP_NB_TLC_cfg {
    prove system;
    prove deciding using system;
    prove telling using system, deciding;
    prove spreading using system, deciding, telling;
    prove lost using system, telling, spreading;
    prove reasons using system, deciding, telling, lost;
    prove AC1, AC2, AC3_1 using system, deciding, telling, lost, reasons;
}
