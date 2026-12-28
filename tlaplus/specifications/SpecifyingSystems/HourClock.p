// HourClock.tla, HourClock2.tla and LiveHourClock.tla as P: a Clock is the hour clock, hr its variable, and each tick
// (HCnxt) an eTick it sends itself, so P's fair scheduler gives LSpec's WF_hr(HCnxt). A Clock2 ticks by HCnxt2,
// hr % 12 + 1. HourClock2's THEOREM HC <=> HC2 is two spec machines: HC2 checks each Clock step is an HCnxt2 step,
// HC each Clock2 step an HCnxt one. The APHourClock* cfgs are Apalache's typed copies of the same specs.
// P differs: HCini's hour is choose(12) + 1, any of 1..12; LSpec's AlwaysTick and AllTimes are PTst's.

event eTick;
event eHour: (clock: machine, hr: int); // a Clock's hour, for specs
event eHour2: (clock: machine, hr: int); // a Clock2's

// HCnxt
fun Next(hr: int): int {
    if (hr != 12) {
        return hr + 1;
    }
    return 1;
}

// HCnxt2
fun Next2(hr: int): int {
    return hr % 12 + 1;
}

machine Clock {
    var hr: int;
    start state Start { // HCini
        entry {
            hr = choose(12) + 1;
            announce eHour, (clock = this, hr = hr);
            send this, eTick;
            goto Ticking;
        }
    }
    state Ticking {
        on eTick do {
            hr = Next(hr);
            announce eHour, (clock = this, hr = hr);
            send this, eTick;
        }
    }
}

machine Clock2 {
    var hr: int;
    start state Start {
        entry {
            hr = choose(12) + 1;
            announce eHour2, (clock = this, hr = hr);
            send this, eTick;
            goto Ticking;
        }
    }
    state Ticking {
        on eTick do {
            hr = Next2(hr);
            announce eHour2, (clock = this, hr = hr);
            send this, eTick;
        }
    }
}

// HC => HC2: a Clock starts in HCini and steps by HCnxt2
spec HC2 observes eHour {
    var hrs: map[machine, int];
    start state Watching {
        on eHour do (m: (clock: machine, hr: int)) {
            assert 1 <= m.hr && m.hr <= 12, "HCini";
            assert !(m.clock in hrs) || m.hr == Next2(hrs[m.clock]), "not an HCnxt2 step";
            hrs[m.clock] = m.hr;
        }
    }
}

// HC2 => HC: a Clock2 starts in HCini and steps by HCnxt
spec HC observes eHour2 {
    var hrs: map[machine, int];
    start state Watching {
        on eHour2 do (m: (clock: machine, hr: int)) {
            assert 1 <= m.hr && m.hr <= 12, "HCini";
            assert !(m.clock in hrs) || m.hr == Next(hrs[m.clock]), "not an HCnxt step";
            hrs[m.clock] = m.hr;
        }
    }
}
init-condition HC2.hrs == default(map[machine, int]) && HC.hrs == default(map[machine, int]);

// A tick goes to a clock that has started
Lemma ticks {
    invariant to_clock: forall (e: eTick, m: machine) :: sent e && e targets m ==> m is Clock || m is Clock2;
    invariant to_ticking: forall (e: eTick, c: Clock) :: sent e && e targets c ==> !(c is Start);
    invariant to_ticking2: forall (e: eTick, c: Clock2) :: sent e && e targets c ==> !(c is Start);
}
// HC's []HCini (HourClock_proof's HCini_Invariant)
Theorem HCini {
    invariant clock: forall (c: Clock) :: !(c is Start) ==> 1 <= c.hr && c.hr <= 12;
}
// HC2's []HCini
Theorem HCini2 {
    invariant clock2: forall (c: Clock2) :: !(c is Start) ==> 1 <= c.hr && c.hr <= 12;
}
// Each spec's last hour is the clock's: the asserts above then hold
Theorem Equivalent {
    invariant hc2_seen: forall (c: Clock) :: (c in HC2.hrs) == !(c is Start) && (c in HC2.hrs ==> HC2.hrs[c] == c.hr);
    invariant hc_seen: forall (c: Clock2) :: (c in HC.hrs) == !(c is Start) && (c in HC.hrs ==> HC.hrs[c] == c.hr);
}

// HourClock.cfg and its Apalache copies in HourClock/, Composing/ and Liveness/: SPECIFICATION HC, INVARIANT HCini
Proof HourClock_cfg {
    prove ticks, HCini;
}
Proof HourClock_APHourClock_cfg {
    prove ticks, HCini;
}
Proof Composing_APHourClock_cfg {
    prove ticks, HCini;
}
Proof Liveness_APHourClock_cfg {
    prove ticks, HCini;
}
// HourClock_proof.tla (in HourClock/, Composing/, Liveness/, RealTime/): HC => []HCini
Proof HourClock_proof {
    prove ticks, HCini;
}
// HourClock2.cfg: SPECIFICATION HC, PROPERTY HC2; the other half of HC <=> HC2 comes with it
Proof HourClock2_cfg {
    prove ticks, HCini, HCini2, Equivalent;
}
// APHourClock2.cfg: SPECIFICATION HC2, INVARIANT HCini
Proof APHourClock2_cfg {
    prove ticks, HCini2;
}
// LiveHourClock.cfg: LSpec's TypeInvariance here, AlwaysTick and AllTimes PTst's. APLiveHourClock.cfg: INVARIANT HCini
Proof LiveHourClock_cfg {
    prove ticks, HCini;
}
Proof APLiveHourClock_cfg {
    prove ticks, HCini;
}
