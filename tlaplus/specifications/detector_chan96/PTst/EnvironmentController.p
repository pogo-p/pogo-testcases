// EnvironmentController.cfg's world: N = 3, T = 1, d0 = 2 (and 0, so that time-outs must grow), SendPoint = 2,
// PredictPoint = 3, DELTA = PHI = 1
// check: max-steps=3000 schedules=1000
// not reached, not counted: Proc.Start on eAlive, eCrash, eTick defer (processes start before the clock)
// not reached, not counted: StrongCompleteness.Incomplete on eCrashed do (T = 1: one crash only)
init-condition T() == 1 && (d0() == 2 || d0() == 0) && SP() == 2 && PP() == 3 && DELTA() == 1 && PHI() == 1;

machine Main {
    start state Init {
        entry {
            new Proc();
            new Proc();
            new Proc();
            new Clock();
        }
    }
}

// TypeOK's bounds: time-outs up to maxDelta, ages and times since last heard (at most a time-out plus 1) up to maxAge
spec Bounds observes eState {
    start state Watching {
        on eState do (s: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int])) {
            var k: int;
            var maxAge: int;
            var q: machine;
            k = SP() * PP() * PHI() / DELTA() + 1;
            maxAge = k * SP() * PP() * PHI();
            assert s.top <= maxAge, "a time-out past maxDelta";
            assert s.top + 1 <= maxAge, "a time since last heard past maxAge";
            foreach (q in keys(s.pending)) {
                assert s.now - s.pending[q] <= maxAge, "an age past maxAge";
            }
        }
    }
}

// Time-outs grow: a process suspects another again only with a longer time-out, as it heard from it meanwhile
spec Growing observes eSuspect {
    var last: map[Proc, map[machine, int]];
    start state Watching {
        on eSuspect do (s: (i: Proc, j: machine, delta: int)) {
            if (s.i in last && s.j in last[s.i]) {
                assert s.delta > last[s.i][s.j], "suspected again with the same time-out";
            } else if (!(s.i in last)) {
                last[s.i] = default(map[machine, int]);
            }
            last[s.i][s.j] = s.delta;
        }
    }
}

// StrongCompleteness: eventually every crashed process is suspected by every correct one, for good
spec StrongCompleteness observes eState, eCrashed {
    var sus: map[Proc, set[machine]];
    var crashed: set[machine];
    start cold state Complete {
        on eState do (s: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int])) {
            sus[s.p] = s.suspected;
            Judge();
        }
        on eCrashed do (c: (p: Proc)) {
            crashed += (c.p);
            Judge();
        }
    }
    hot state Incomplete {
        on eState do (s: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int])) {
            sus[s.p] = s.suspected;
            Judge();
        }
        on eCrashed do (c: (p: Proc)) {
            crashed += (c.p);
            Judge();
        }
    }
    fun Judge() {
        var i: Proc;
        var j: machine;
        foreach (i in keys(sus)) {
            foreach (j in crashed) {
                if (!(i in crashed) && !(j in sus[i])) {
                    goto Incomplete;
                }
            }
        }
        goto Complete;
    }
}

// EventuallyStrongAccuracy: eventually no correct process suspects a correct one, for good
spec EventuallyStrongAccuracy observes eState, eCrashed {
    var sus: map[Proc, set[machine]];
    var crashed: set[machine];
    start cold state Accurate {
        on eState do (s: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int])) {
            sus[s.p] = s.suspected;
            Judge();
        }
        on eCrashed do (c: (p: Proc)) {
            crashed += (c.p);
            Judge();
        }
    }
    hot state Inaccurate {
        on eState do (s: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int])) {
            sus[s.p] = s.suspected;
            Judge();
        }
        on eCrashed do (c: (p: Proc)) {
            crashed += (c.p);
            Judge();
        }
    }
    fun Judge() {
        var i: Proc;
        var j: machine;
        foreach (i in keys(sus)) {
            foreach (j in sus[i]) {
                if (!(i in crashed) && !(j in crashed)) {
                    goto Inaccurate;
                }
            }
        }
        goto Accurate;
    }
}

test tcEnvironmentController [main=Main]:
    assert Bounds, Growing, StrongCompleteness, EventuallyStrongAccuracy in { Main, Proc, Clock };
