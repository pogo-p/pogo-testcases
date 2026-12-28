// Chameneos.tla as P: a Chameneos machine per creature and the meeting place (TLA's meetingPlace and numMeetings) a
// Mall machine serving one eEnter at a time, as TLA's Meet reads and writes both in one step. A creature asks to
// enter; the mall keeps it waiting if empty and fewer than N meetings were held, fades it if N were, or else meets
// it with the waiting one, both taking the complement colour. A request carries the creature's meeting count, the
// answer its new one. A creature's colour and count are TLA's chameneoses[cid]; Faded is a state. The mall announces
// meetings and creatures their counts for PTst.

enum Color { Blue, Red, Yellow }

event eEnter: (c: Chameneos, color: Color, met: int);
event eMet: (color: Color, met: int);
event eFade;
event eMeeting: (a: Chameneos, b: Chameneos, meetings: int);
event eCount: (c: Chameneos, met: int, faded: bool);

pure N(): int;
pure mall(): Mall;
init-condition N() >= 1 && mall() is Mall;
init-condition forall (m: Mall) :: m == mall();

machine Mall {
    var waiting: Chameneos; // null for MeetingPlaceEmpty
    var wColor: Color;
    var wMet: int;
    var meetings: int;      // numMeetings
    start state Start {
        defer eEnter;
        entry {
            waiting = default(Chameneos);
            meetings = 0;
            goto Open;
        }
    }
    state Open {
        on eEnter do (m: (c: Chameneos, color: Color, met: int)) { // Meet
            var color: Color;
            if (waiting == default(Chameneos)) {
                if (meetings < N()) {
                    waiting = m.c;
                    wColor = m.color;
                    wMet = m.met;
                } else {
                    send m.c, eFade;
                }
            } else {
                color = Complement(m.color, wColor);
                meetings = meetings + 1;
                announce eMeeting, (a = waiting, b = m.c, meetings = meetings);
                send waiting, eMet, (color = color, met = wMet + 1);
                send m.c, eMet, (color = color, met = m.met + 1);
                waiting = default(Chameneos);
            }
        }
    }
    fun Complement(a: Color, b: Color): Color {
        if (a == b) {
            return a;
        }
        if (a != Blue && b != Blue) {
            return Blue;
        }
        if (a != Red && b != Red) {
            return Red;
        }
        return Yellow;
    }
}

machine Chameneos {
    var color: Color;
    var met: int;
    start state Start {
        entry { // Init: any colour
            color = Blue;
            if ($) {
                color = Red;
            } else if ($) {
                color = Yellow;
            }
            met = 0;
            send mall(), eEnter, (c = this, color = color, met = met);
            goto Trying;
        }
    }
    state Trying {
        on eMet do (m: (color: Color, met: int)) {
            color = m.color;
            met = m.met;
            announce eCount, (c = this, met = met, faded = false);
            send mall(), eEnter, (c = this, color = color, met = met);
        }
        on eFade do {
            announce eCount, (c = this, met = met, faded = true);
            goto Faded;
        }
    }
    state Faded {}
}

Lemma setup {
    invariant mall_one: N() >= 1 && mall() is Mall && forall (m: Mall) :: m == mall();
}
Lemma routing {
    invariant enter_to: forall (e: eEnter, m: machine) :: sent e && e targets m ==> m is Mall && e.c is Chameneos;
    invariant met_to: forall (e: eMet, m: machine) :: sent e && e targets m ==> m is Chameneos;
    invariant fade_to: forall (e: eFade, m: machine) :: sent e && e targets m ==> m is Chameneos;
}
// A creature's count never passes the meetings held: each meeting adds one to the mall's count and to two creatures'
// (before the mall starts, nothing has met)
Lemma counts {
    invariant mall_counts: forall (m: Mall) :: !(m is Start) ==> 0 <= m.meetings && m.meetings <= N() &&
        (m.waiting != default(Chameneos) ==> m.meetings < N() && 0 <= m.wMet && m.wMet <= m.meetings);
    invariant enter_met: forall (e: eEnter) :: inflight e ==> 0 <= e.met &&
        (mall() is Start ==> e.met == 0) && (!(mall() is Start) ==> e.met <= mall().meetings);
    invariant met_met: forall (e: eMet) :: inflight e ==> !(mall() is Start) && 1 <= e.met &&
        e.met <= mall().meetings;
    invariant own_met: forall (c: Chameneos) :: !(c is Start) ==> 0 <= c.met &&
        (mall() is Start ==> c.met == 0) && (!(mall() is Start) ==> c.met <= mall().meetings);
}
// TypeOK: a creature's count is in 0..N, as numMeetings is; the colours are P's type
Theorem TypeOK {
    invariant met_range: forall (c: Chameneos) :: !(c is Start) ==> 0 <= c.met && c.met <= N();
}

// Chameneos.cfg: INVARIANTS TypeOK SumMet, for N = M = 4; TypeOK here for any N and M. Not proved: SumMet sums
// every creature's count (2N once N meetings were held), not first-order; PTst's spec checks it.
Proof Chameneos_cfg {
    prove setup;
    prove routing using setup;
    prove counts using setup, routing;
    prove TypeOK using setup, counts;
}
