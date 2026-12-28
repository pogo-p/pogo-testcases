// MCRealTimeHourClock.tla as P: the hour clock with real time, now in 0..MaxReal, and HCTime's timer t, which a
// tick resets and passing time raises; a tick needs t >= SecondsPerHour - Rho and time can't take t past
// SecondsPerHour + Rho. An RTClock holds hr, now and t: BigNext's steps move all three at once, each step an eStep it
// sends itself, a tick or time passing.
// P differs: MC.cfg's constants are funs (choose needs a bound); a step that would take t past its bound stutters. The
// cfg's Fairness is commented out, so a run may stop anywhere: ErrorTemporal, [](now # 4 => <>[](now # 4)), then
// fails exactly when now comes to 4 after a state with now # 4 (TLC's lasso stutters there). Spec ErrorTemporal
// asserts that never happens, and the proof finds the trace.
// verify: machines=1 depth=4

event eStep;
event eNow: int; // now, for specs

fun rho(): int { return 1; }
fun maxReal(): int { return 5; }
fun secondsPerHour(): int { return 2; }

// HCnxt
fun Next(hr: int): int {
    if (hr != 12) {
        return hr + 1;
    }
    return 1;
}

machine RTClock {
    var hr: int;
    var now: int;
    var t: int;
    start state Start { // BigInit
        entry {
            hr = choose(12) + 1;
            now = choose(maxReal() + 1);
            t = 0;
            announce eNow, now;
            send this, eStep;
            goto Running;
        }
    }
    state Running {
        on eStep do { // BigNext
            var tick: bool;
            var d: int;
            tick = $ && t >= secondsPerHour() - rho();
            d = choose(maxReal() - now + 1); // NowNext's now' > now, or 0 for [NowNext]_now's stutter
            if (tick) { // HCnxt with now unchanged: NowNext leaves hr alone
                hr = Next(hr);
                t = 0;
                d = 0;
            } else if (t + d <= secondsPerHour() + rho()) {
                t = t + d;
            } else {
                d = 0;
            }
            now = now + d;
            announce eNow, now;
            send this, eStep;
        }
    }
}

// ErrorTemporal, as it reads with no fairness: now never comes to 4 after a state where it wasn't
spec ErrorTemporal observes eNow {
    var away: bool; // a state had now # 4
    start state Watching {
        on eNow do (now: int) {
            assert !(away && now == 4), "ErrorTemporal: now came to 4, where the run may stay";
            if (now != 4) {
                away = true;
            }
        }
    }
}
init-condition !ErrorTemporal.away;

Lemma steps {
    invariant to_running: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is RTClock && !(m is Start);
}
// HCini, Real and HCTime's MaxTime
Theorem HCTime {
    invariant bounds: forall (c: RTClock) :: !(c is Start) ==> 1 <= c.hr && c.hr <= 12 && 0 <= c.now &&
        c.now <= maxReal() && 0 <= c.t && c.t <= secondsPerHour() + rho();
}

// MCRealTimeHourClock.cfg: INIT BigInit, NEXT BigNext, PROPERTY ErrorTemporal, which fails
Proof MCRealTimeHourClock_cfg {
    prove steps, HCTime;
}
