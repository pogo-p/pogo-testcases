// The HourClock cfgs' world: a Clock and a Clock2. LiveHourClock.cfg's AllTimes is spec AllTimes; AlwaysTick, that
// hr keeps changing, comes with it, as each tick changes hr
// check: schedules=200 max-steps=200
machine Main {
    start state Init {
        entry {
            new Clock();
            new Clock2();
        }
    }
}

// AllTimes: every clock comes to show each of the 12 hours, again and again
spec AllTimes observes eHour, eHour2 {
    var shown: map[machine, set[int]]; // the hours each clock showed since the last round
    start hot state Missing {
        on eHour do (m: (clock: machine, hr: int)) { Show(m.clock, m.hr); }
        on eHour2 do (m: (clock: machine, hr: int)) { Show(m.clock, m.hr); }
    }
    cold state Round {
        on eHour do (m: (clock: machine, hr: int)) { Show(m.clock, m.hr); }
        on eHour2 do (m: (clock: machine, hr: int)) { Show(m.clock, m.hr); }
    }

    fun Show(clock: machine, hr: int) {
        var c: machine;
        if (!(clock in shown)) {
            shown[clock] = default(set[int]);
        }
        shown[clock] += (hr);
        foreach (c in keys(shown)) {
            if (sizeof(shown[c]) < 12) {
                goto Missing;
            }
        }
        shown = default(map[machine, set[int]]);
        goto Round;
    }
}

test tcHourClock [main=Main]: assert HC, HC2, AllTimes in { Main, Clock, Clock2 };
