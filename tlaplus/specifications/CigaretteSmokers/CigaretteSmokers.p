// CigaretteSmokers.tla as P: a Smoker machine per ingredient (TLA's smokers, keyed by the one each has) and a Dealer
// machine (dealer). The dealer puts an offer on the table, all ingredients but one, by sending it to every smoker
// (Init's dealer \in Offers, and stopSmoking's dealer'); the smoker whose ingredient completes it smokes
// (startSmoking), the others drop it, and once done it tells the dealer, which offers again. TLA's startSmoking sets
// every smoker's flag at once; here each smoker decides on its own copy. Offers are numbered (round) so that a smoker
// takes each once. Smokers announce smoking for PTst.

event eOffer: (table: set[Smoker], round: int);
event eStop;
event eDone;
event eSmoking: (s: Smoker, smoking: bool);

// Ingredients: all() holds every smoker; offers() the ingredient each offer leaves out (Offers, all but one each)
pure all(): set[Smoker];
pure offers(): set[Smoker];
pure dealer(): Dealer;
init-condition forall (s: Smoker) :: s in all();
init-condition !(default(Smoker) in all()) && !(default(Smoker) in offers()) && sizeof(offers()) > 0;
init-condition forall (s: Smoker) :: s in offers() ==> s in all();
init-condition dealer() is Dealer && forall (d: Dealer) :: d == dealer();

machine Dealer {
    var table: set[Smoker];
    var round: int;
    start state Start {
        entry { // Init's offer, as if a round 0 were done
            round = 0;
            send this, eDone;
            goto Waiting;
        }
    }
    state Waiting {
        on eDone do {
            Offer();
        }
    }
    fun Offer() {
        var s: Smoker;
        round = round + 1;
        table = all();
        table -= (choose(offers()));
        foreach (s in all())
            invariant forall new (e: event) :: e is eOffer;
            invariant forall new (e: eOffer) :: e.table == table && e.round == round;
            invariant forall new (e: eOffer) :: forall (m: machine) :: e targets m ==> m is Smoker;
            invariant forall (t: Smoker) :: !(t is Smoking) && (!(t is Start) ==> t.seen < round);
        {
            send s, eOffer, (table = table, round = round);
        }
    }
}

machine Smoker {
    var seen: int; // the round it last smoked on
    start state Start {
        entry {
            seen = 0;
            goto Idle;
        }
    }
    state Idle {
        on eOffer do (m: (table: set[Smoker], round: int)) {
            if (!(this in m.table) && m.round > seen) { // {r} \cup dealer = Ingredients, as an offer lacks one
                seen = m.round;
                announce eSmoking, (s = this, smoking = true);
                send this, eStop;
                goto Smoking;
            }
        }
    }
    state Smoking {
        ignore eOffer;
        on eStop do { // stopSmoking
            announce eSmoking, (s = this, smoking = false);
            send dealer(), eDone;
            goto Idle;
        }
    }
}

Lemma setup {
    invariant everyone: forall (s: Smoker) :: s in all();
    invariant offers_in: !(default(Smoker) in all()) && !(default(Smoker) in offers()) && sizeof(offers()) > 0;
    invariant offers_all: forall (s: Smoker) :: s in offers() ==> s in all();
    invariant one_dealer: dealer() is Dealer && forall (d: Dealer) :: d == dealer();
}
Lemma routing {
    invariant offer_to: forall (e: eOffer, m: machine) :: sent e && e targets m ==> m is Smoker;
    invariant stop_to: forall (e: eStop, m: machine) :: sent e && e targets m ==> m is Smoker;
    invariant done_to: forall (e: eDone, m: machine) :: sent e && e targets m ==> m is Dealer;
}
// TypeOK: the table holds an offer, all ingredients but one of offers()
Theorem TypeOK {
    invariant table_offer: forall (d: Dealer) :: !(d is Start) && d.round >= 1 ==> exists (m: Smoker) ::
        m in offers() && !(m in d.table) && forall (s: Smoker) :: s != m ==> s in d.table;
}
// Before the dealer starts, nothing has happened; after, an offer a smoker hasn't smoked on is the current one, and
// while it is out, or its smoker smokes, or tells it is done, nothing else is
Lemma round {
    invariant before: forall (s: Smoker, e: eOffer, f: eDone, g: eStop) :: dealer() is Start ==> !(s is Smoking) &&
        (!(s is Start) ==> s.seen == 0) && !inflight e && !inflight f && !inflight g;
    invariant rounds: !(dealer() is Start) ==> dealer().round >= 0;
    invariant seen_past: forall (s: Smoker) :: !(s is Start) && !(dealer() is Start) ==> 0 <= s.seen &&
        s.seen <= dealer().round;
    invariant offer_past: forall (e: eOffer) :: inflight e ==> !(dealer() is Start) && 1 <= e.round &&
        e.round <= dealer().round && (e.round == dealer().round ==> e.table == dealer().table);
    invariant offer_open: forall (e: eOffer, s: Smoker, t: Smoker, f: eDone) :: inflight e && e targets s &&
        !(s in e.table) && (s is Start || e.round > s.seen) ==> e.round == dealer().round && !(t is Smoking) &&
        !inflight f;
    invariant smoking: forall (s: Smoker, t: Smoker, f: eDone) :: s is Smoking ==> s.seen == dealer().round &&
        (t is Smoking ==> s == t) && !inflight f;
    invariant stop_smoking: forall (e: eStop, s: Smoker) :: inflight e && e targets s ==> s is Smoking;
    invariant one_stop: forall (e: eStop, f: eStop) :: inflight e && inflight f ==> e == f;
    invariant done_alone: forall (e: eDone, f: eDone, s: Smoker) :: inflight e ==> !(s is Smoking) &&
        (!(s is Start) ==> s.seen <= dealer().round) && (inflight f ==> e == f);
    invariant done_taken: forall (e: eDone, f: eOffer, s: Smoker) :: inflight e && inflight f && f targets s &&
        !(s in f.table) ==> !(s is Start) && f.round <= s.seen;
}
// AtMostOne: at most one smoker smokes
Theorem AtMostOne {
    invariant at_most_one: forall (s: Smoker, t: Smoker) :: s is Smoking && t is Smoking ==> s == t;
}

// CigaretteSmokers.cfg: INVARIANTS TypeOK AtMostOne, for three ingredients and every offer; here any
Proof CigaretteSmokers_cfg {
    prove setup, routing, TypeOK, round, AtMostOne;
}
// APCigaretteSmokers.cfg: the same, for Apalache
Proof APCigaretteSmokers_cfg {
    prove setup, routing, TypeOK, round, AtMostOne;
}
// CigaretteSmokers_proof.tla: THEOREMS TypeCorrect and AtMostOneCorrect
Proof CigaretteSmokers_proof {
    prove setup, routing, TypeOK, round, AtMostOne;
}
