// Huang.cfg's world, smaller: a leader and two or three processes, one() = 8 (denominators up to 8)
// check: max-steps=300 schedules=20000 ints=0..8
init-condition one() == 8;

fun Run(n: int) {
    var i: int;
    while (i < n) {
        new Proc();
        i = i + 1;
    }
}
machine Three { start state Init { entry { Run(3); } } }
machine Four { start state Init { entry { Run(4); } } }

// TypeOK's sum (the weights of the processes and of the messages in flight make one()), Safe (once detected, all
// are idle with no message in flight, and stay so) and Live (termination is detected)
spec Detection observes eState, eWeight, eDetected {
    var active: map[Proc, bool];
    var weight: map[Proc, int];
    var inFlight: int; // weight in messages
    var msgs: int;
    var pending: int;  // messages announced, not yet sent
    // an event a state has no handler for is a violation: eDetected before termination, any step after it
    start cold state Running {
        on eState do (m: (n: Proc, active: bool, weight: int, out: int, got: int)) {
            Update(m.n, m.active, m.weight, m.out, m.got);
        }
    }
    // a step that sends announces first: its message must come
    hot state Unsettled {
        on eWeight do (m: (w: int)) {
            Sent(m.w);
        }
    }
    hot state Terminated {
        on eDetected goto Detected;
    }
    cold state Detected {
    }
    // a step that sends announces first, so the sum is checked once its message is sent
    fun Update(n: Proc, a: bool, w: int, out: int, got: int) {
        active[n] = a;
        weight[n] = w;
        inFlight = inFlight - got;
        if (out > 0) {
            pending = pending + 1;
        }
        if (got > 0) {
            msgs = msgs - 1;
        }
        Settle();
    }
    fun Sent(w: int) {
        inFlight = inFlight + w;
        msgs = msgs + 1;
        pending = pending - 1;
        Settle();
    }
    fun Settle() {
        var p: Proc;
        var sum: int;
        sum = inFlight;
        foreach (p in keys(weight)) {
            sum = sum + weight[p];
        }
        if (pending == 0 && leader() in weight) {
            assert sum == one(), "the weights don't add up to one";
        }
        if (Terminated()) {
            goto Terminated;
        } else if (pending > 0) {
            goto Unsettled;
        } else {
            goto Running;
        }
    }
    // all idle, no message in flight; a process not heard from yet is idle, the leader not yet so
    fun Terminated(): bool {
        var p: Proc;
        if (msgs > 0 || pending > 0 || !(leader() in active)) {
            return false;
        }
        foreach (p in keys(active)) {
            if (active[p]) {
                return false;
            }
        }
        return true;
    }
}

test tcThree [main=Three]: assert Detection in { Three, Proc };
test tcFour [main=Four]: assert Detection in { Four, Proc };
