// EnvironmentController.tla (Chandra and Toueg's eventually perfect failure detector, partial synchrony) as P: a Proc
// machine per process (EPFailureDetector's variables) and a Clock machine for the environment (EnvTick, procPause,
// failed, F). Each global tick the clock gives a step (eTick) to every correct process that must move under PHI and to
// any others it likes; a process sends, predicts or receives by its local clock, as TLA's. Age_Channel's boxes are the
// receiver's buffer: an eAlive is buffered (and acknowledged, so a tick ends once all its messages are buffered) with
// the tick it was sent in, and a receive takes every buffered sender whose message is older than DELTA, any others it
// likes. P differs: a crash happens between ticks; a receive takes all of a sender's buffered messages or none;
// fromLastHeard[i][j] is the steps since j was last heard, up to delta[i][j] + 1 (a suspected j is at that cap, so
// Receive's exception for it changes nothing); maps hold only what isn't d0 or 0. Processes announce their state.

event eTick: (now: int);
event eTicked: (p: Proc);
event eCrash;
event eAlive: (from: Proc, at: int);
event eGot;
event eStart; // the clock's next eTick of a tick
event eState: (p: Proc, now: int, suspected: set[machine], top: int, pending: map[machine, int]);
event eCrashed: (p: Proc);
event eSuspect: (i: Proc, j: machine, delta: int);

pure procs(): set[machine];
pure clock(): Clock;
pure T(): int;     // the most crashes
pure d0(): int;
pure SP(): int;    // SendPoint
pure PP(): int;    // PredictPoint
pure DELTA(): int;
pure PHI(): int;
init-condition forall (m: machine) :: m in procs() == m is Proc;
init-condition clock() is Clock && forall (c: Clock) :: c == clock();
init-condition T() >= 0 && d0() >= 0 && DELTA() >= 0 && PHI() >= 1;
init-condition 0 < PP() && 0 < SP() && PP() % SP() != 0 && SP() % PP() != 0;

machine Proc {
    var clk: int;                   // localClock
    var suspected: set[machine];
    var delta: map[machine, int];   // delta[i][j] where it isn't d0
    var top: int;                   // the largest time-out
    var steps: int;                 // steps taken
    var last: map[machine, int];    // the step a process was last heard at, where it was
    var pending: map[machine, int]; // the tick of a sender's oldest buffered eAlive
    var acks: int;
    start state Start {
        defer eTick, eCrash, eAlive;
        entry {
            clk = 0;
            suspected = default(set[machine]);
            delta = default(map[machine, int]);
            last = default(map[machine, int]);
            pending = default(map[machine, int]);
            acks = 0;
            top = d0();
            steps = 0;
            goto Idle;
        }
    }
    state Idle {
        on eAlive do (m: (from: Proc, at: int)) {
            Buffer(m.from, m.at);
        }
        on eCrash do { // Crash
            announce eCrashed, (p = this,);
            goto Crashed;
        }
        on eTick do (t: (now: int)) {
            var next: int;
            var q: machine;
            next = 0; // LocallyTick, from the clock and time-outs before the step
            if (SP() >= clk || PP() >= clk || top >= clk) {
                next = clk + 1;
            }
            if (clk % PP() != 0 && clk % SP() == 0) { // SendAlive
                clk = next;
                steps = steps + 1;
                acks = 0;
                foreach (q in procs())
                    invariant forall new (e: event) :: e is eAlive;
                    invariant forall new (e: eAlive) :: e.from == this;
                    invariant forall new (e: eAlive) :: forall (m: machine) :: e targets m ==> m is Proc;
                {
                    send q, eAlive, (from = this, at = t.now);
                }
                announce eState, (p = this, now = t.now, suspected = suspected, top = top, pending = pending);
                goto Sending;
            } else if (clk % PP() == 0 && clk % SP() != 0) { // Predict
                foreach (q in procs())
                    invariant forall new (e: event) :: false;
                    invariant forall (m: machine) :: m in delta ==> d0() <= delta[m] && delta[m] <= top;
                    invariant forall (m: machine) :: m in last ==> 0 <= last[m] && last[m] <= steps;
                {
                    if (steps - Last(q) > Delta(q) && !(q in suspected)) {
                        suspected += (q);
                        announce eSuspect, (i = this, j = q, delta = Delta(q));
                    }
                }
                clk = next;
                steps = steps + 1;
            } else { // Receive
                clk = next;
                steps = steps + 1;
                Receive(t.now);
            }
            announce eState, (p = this, now = t.now, suspected = suspected, top = top, pending = pending);
            send clock(), eTicked, (p = this,);
        }
    }
    state Sending { // until every eAlive of this tick is buffered
        on eAlive do (m: (from: Proc, at: int)) {
            Buffer(m.from, m.at);
        }
        on eGot do {
            acks = acks + 1;
            if (acks == sizeof(procs())) {
                send clock(), eTicked, (p = this,);
                goto Idle;
            }
        }
    }
    state Crashed { // its messages are dropped
        on eAlive do (m: (from: Proc, at: int)) {
            send m.from, eGot;
        }
    }

    fun Buffer(from: machine, at: int) {
        if (!(from in pending)) {
            pending[from] = at;
        }
        send from, eGot;
    }
    // Receive: senders heard from are trusted again, and those that were suspected get a longer time-out
    fun Receive(now: int) {
        var q: machine;
        var d: int;
        foreach (q in procs())
            invariant forall new (e: event) :: false;
            invariant d0() <= top && 0 <= steps;
            invariant forall (m: machine) :: m in delta ==> d0() <= delta[m] && delta[m] <= top;
            invariant forall (m: machine) :: m in last ==> 0 <= last[m] && last[m] <= steps;
        {
            if (q in pending && (now - pending[q] > DELTA() || $)) { // DELTAConstraint
                if (q in suspected) {
                    d = Delta(q) + 1;
                    delta[q] = d;
                    if (d > top) {
                        top = d;
                    }
                    suspected -= (q);
                }
                last[q] = steps;
                pending -= (q);
            }
        }
    }
    fun Delta(q: machine): int {
        if (q in delta) {
            return delta[q];
        }
        return d0();
    }
    fun Last(q: machine): int {
        if (q in last) {
            return last[q];
        }
        return 0;
    }
}

machine Clock {
    var now: int;
    var correct: set[machine];
    var F: int;                     // crashes so far
    var skipped: map[machine, int]; // procPause - 1: ticks a correct process went without a step
    var starting: set[machine];     // processes to be given a step this tick
    var moving: set[machine];       // processes given a step this tick, not yet done
    start state Start {
        entry {
            now = 0;
            skipped = default(map[machine, int]);
            starting = default(set[machine]);
            moving = default(set[machine]);
            F = 0;
            correct = procs();
            Tick();
        }
    }
    state Starting { // one eTick a step
        defer eTicked;
        on eStart do {
            var p: machine;
            p = choose(starting);
            starting -= (p);
            moving += (p);
            send p, eTick, (now = now,);
            if (sizeof(starting) > 0) {
                send this, eStart;
            } else {
                goto Ticking;
            }
        }
    }
    state Ticking {
        on eTicked do (t: (p: Proc)) {
            moving -= (t.p);
            if (sizeof(moving) == 0) {
                Tick();
            }
        }
    }
    // EnvTick, then who steps in the next tick: every correct process that would break PHIConstraint by waiting
    // longer, one more, and any others
    fun Tick() {
        var p: machine;
        var first: machine;
        if (F < T() && sizeof(correct) > 0 && $) { // Crash
            p = choose(correct);
            correct -= (p);
            F = F + 1;
            send p, eCrash;
        }
        if (sizeof(correct) == 0) {
            goto Ticking;
        } else {
            now = now + 1;
            first = choose(correct);
            skipped[first] = 0;
            starting += (first);
            foreach (p in correct)
                invariant forall new (e: event) :: e is eCrash;
                invariant first in starting;
                invariant forall (m: machine) :: m in starting ==> m in correct;
                invariant forall (m: machine) :: m in skipped ==> 0 <= skipped[m] && skipped[m] + 1 <= PHI();
            {
                if (p != first) {
                    if (Skipped(p) + 1 >= PHI() || $) {
                        skipped[p] = 0;
                        starting += (p);
                    } else {
                        skipped[p] = Skipped(p) + 1;
                    }
                }
            }
            send this, eStart;
            goto Starting;
        }
    }
    fun Skipped(p: machine): int {
        if (p in skipped) {
            return skipped[p];
        }
        return 0;
    }
}

Lemma setup {
    invariant consts: T() >= 0 && d0() >= 0 && DELTA() >= 0 && PHI() >= 1 && 0 < PP() && 0 < SP();
    invariant proc_set: forall (m: machine) :: m in procs() == m is Proc;
    invariant one_clock: clock() is Clock && forall (c: Clock) :: c == clock();
}
Lemma routing {
    invariant tick_to: forall (e: eTick, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant crash_to: forall (e: eCrash, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant alive_to: forall (e: eAlive, m: machine) :: sent e && e targets m ==> m is Proc && e.from is Proc;
    invariant got_to: forall (e: eGot, m: machine) :: sent e && e targets m ==> m is Proc;
    invariant ticked_to: forall (e: eTicked, m: machine) :: sent e && e targets m ==> m is Clock;
    invariant start_to: forall (e: eStart, m: machine) :: sent e && e targets m ==> m is Clock;
}
// The environment: the correct are processes, a crashed one isn't among them and gets no step
Lemma environment {
    invariant correct_procs: forall (c: Clock, m: machine) :: !(c is Start) && m in c.correct ==> m is Proc;
    invariant moving_correct: forall (c: Clock, m: machine) :: !(c is Start) && m in c.moving ==> m in c.correct;
    invariant crashed_out: forall (p: Proc) :: p is Crashed ==> !(clock() is Start) && !(p in clock().correct);
    invariant crash_out: forall (e: eCrash, p: Proc) :: inflight e && e targets p ==> !(clock() is Start) &&
        !(p in clock().correct) && !(p is Crashed) && !(p is Sending);
    invariant crash_one: forall (e: eCrash, f: eCrash, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant tick_correct: forall (e: eTick, p: Proc) :: inflight e && e targets p ==> !(clock() is Start) &&
        p in clock().moving;
}
// One step at a time: the clock hands out a tick's steps one by one to processes not yet given one; a process given a
// step has its eTick, is sending, or has told the clock it is done, one only
Lemma steps {
    invariant start_pending: forall (e: eStart) :: inflight e ==> clock() is Starting &&
        exists (m: machine) :: m in clock().starting;
    invariant start_one: forall (e: eStart, f: eStart) :: inflight e && inflight f ==> e == f;
    invariant starting_correct: forall (c: Clock, m: machine) :: !(c is Start) && m in c.starting ==>
        m in c.correct && !(m in c.moving);
    invariant ticking_started: forall (c: Clock, m: machine) :: c is Ticking ==> !(m in c.starting);
    invariant sending_moving: forall (p: Proc) :: p is Sending ==> !(clock() is Start) && p in clock().moving;
    invariant ticked_moving: forall (e: eTicked) :: inflight e ==> e.p is Proc && !(clock() is Start) &&
        e.p in clock().moving;
    invariant tick_idle: forall (e: eTick, p: Proc) :: inflight e && e targets p ==> !(p is Sending) &&
        !(p is Crashed);
    invariant tick_one: forall (e: eTick, f: eTick, p: Proc) :: inflight e && inflight f && e targets p &&
        f targets p ==> e == f;
    invariant ticked_alone: forall (e: eTicked, f: eTick, p: Proc) :: inflight e && e.p == p ==> !(p is Sending) &&
        !(inflight f && f targets p);
    invariant ticked_one: forall (e: eTicked, f: eTicked) :: inflight e && inflight f && e.p == f.p ==> e == f;
}
// TypeOK, as far as it is about one step: F in 0..T, procPause in 0..PHI for the correct, time-outs from d0 up to the
// largest, and fromLastHeard from 0 (a process was last heard at a step taken)
Theorem TypeOK {
    invariant failures: forall (c: Clock) :: !(c is Start) ==> 0 <= c.F && c.F <= T();
    invariant pauses: forall (c: Clock, p: machine) :: !(c is Start) && p in c.skipped ==> 0 <= c.skipped[p] &&
        c.skipped[p] + 1 <= PHI();
    invariant timeouts: forall (p: Proc, q: machine) :: !(p is Start) && q in p.delta ==> d0() <= p.delta[q] &&
        p.delta[q] <= p.top;
    invariant top_d0: forall (p: Proc) :: !(p is Start) ==> d0() <= p.top && 0 <= p.steps;
    invariant heard: forall (p: Proc, q: machine) :: !(p is Start) && q in p.last ==> 0 <= p.last[q] &&
        p.last[q] <= p.steps;
}

// EnvironmentController.cfg: INVARIANT TypeOK, PROPERTIES StrongCompleteness EventuallyStrongAccuracy, for N = 3.
// Not proved: TypeOK's bounds maxDelta and maxAge (time-outs stop growing and messages get delivered, an argument over
// ticks) and the two properties (<>[]); PTst checks them all, and that a suspicion comes back only with a longer
// time-out.
Proof EnvironmentController_cfg {
    prove setup, routing, environment, steps, TypeOK;
}
