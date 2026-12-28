// ReadersWriters.tla as P: readers and writers share a resource, served fairly from one queue. The resource is a
// machine holding TLA's readers, writers and waiting; an actor is a machine that asks to read or to write, waits to be
// let in, and says when it stops. TryRead and TryWrite are the resource taking an eAsk, Stop its taking an eStop, and
// ReadOrWrite, the step that lets in the head of the queue, its own eServe, sent whenever the head may have become
// servable. Any number of actors. P differs: an actor asks for one thing at a time, where TLA's may wait to read and to
// write at once (two actors here); and it hears of being let in, and of having left, in a message after the step.

enum tOp { READ, WRITE }
type tAsk = (op: tOp, who: Actor);

event eAsk: tAsk;
event eServe;              // the resource's own step
event eGranted: tAsk;      // the ask, let in
event eLeave;              // an actor's own step out of the resource
event eStop: (who: Actor);
event eStopped;

pure resource(): Resource;
init-condition resource() is Resource;

machine Resource {
    var readers: set[machine];
    var writers: set[machine];
    var waiting: seq[tAsk];

    start state Serving {
        on eAsk do (m: tAsk) { // TryRead, TryWrite
            waiting += (sizeof(waiting), m);
            send this, eServe;
        }
        on eServe do { // ReadOrWrite
            var head: tAsk;
            if (sizeof(waiting) > 0 && sizeof(writers) == 0) {
                head = waiting[0];
                if (head.op == READ) {
                    readers += (head.who);
                } else if (sizeof(readers) == 0) {
                    writers += (head.who);
                } else {
                    return;
                }
                waiting -= (0);
                send head.who, eGranted, head;
                send this, eServe;
            }
        }
        on eStop do (m: (who: Actor)) { // StopActivity
            if (m.who in readers) {
                readers -= (m.who);
            } else {
                writers -= (m.who);
            }
            send m.who, eStopped;
            send this, eServe;
        }
    }
}
init-condition forall (r: Resource) :: r == resource(); // one
init-condition forall (r: Resource) :: r.readers == default(set[machine]) && r.writers == default(set[machine]) &&
    r.waiting == default(seq[tAsk]);

machine Actor {
    start state Start {
        entry { Ask(); }
    }
    state Waiting {
        on eGranted do (m: tAsk) {
            send this, eLeave;
            if (m.op == READ) {
                goto Reading;
            }
            goto Writing;
        }
    }
    state Reading {
        on eLeave do { Stop(); }
    }
    state Writing {
        on eLeave do { Stop(); }
    }
    state Stopping {
        on eStopped do { Ask(); }
    }

    fun Ask() {
        if ($) {
            send resource(), eAsk, (op = READ, who = this);
        } else {
            send resource(), eAsk, (op = WRITE, who = this);
        }
        goto Waiting;
    }
    fun Stop() {
        send resource(), eStop, (who = this,);
        goto Stopping;
    }
}

// k is a place in r's queue
pure place(r: Resource, k: int): bool = 0 <= k && k < sizeof(r.waiting);

// TypeOK: readers, writers and the queue hold actors, as do the messages about them
Theorem TypeOK {
    invariant the_resource: resource() is Resource && forall (r: Resource) :: r == resource();
    invariant ask_to: forall (e: eAsk, m: machine) :: sent e ==> e.who is Actor && (e targets m ==> m == resource());
    invariant stop_to: forall (e: eStop, m: machine) :: sent e ==> e.who is Actor && (e targets m ==> m == resource());
    invariant serve_to: forall (e: eServe, m: machine) :: sent e && e targets m ==> m == resource();
    invariant to_actor: forall (e: event, m: machine) ::
        sent e && e targets m && (e is eGranted || e is eLeave || e is eStopped) ==> m is Actor;
    invariant readers: forall (r: Resource, m: machine) :: m in r.readers ==> m is Actor;
    invariant writers: forall (r: Resource, m: machine) :: m in r.writers ==> m is Actor;
    invariant waiting: forall (r: Resource, k: int) :: place(r, k) ==> r.waiting[k].who is Actor;
}
// A waiting actor has one request on its way, or one place in the queue, or the grant on its way
Lemma one_at_a_time {
    invariant asking: forall (e: eAsk) :: inflight e ==> e.who is Waiting;
    invariant queued: forall (r: Resource, k: int) :: place(r, k) ==> r.waiting[k].who is Waiting;
    invariant granted: forall (e: eGranted, a: Actor) :: inflight e && e targets a ==> a is Waiting;
    invariant ask_or_queued: forall (e: eAsk, r: Resource, k: int) ::
        inflight e && place(r, k) ==> r.waiting[k].who != e.who;
    invariant queued_or_granted: forall (e: eGranted, r: Resource, k: int) ::
        inflight e && place(r, k) ==> !(e targets r.waiting[k].who);
    invariant ask_or_granted: forall (e: eAsk, f: eGranted) :: inflight e && inflight f ==> !(f targets e.who);
    invariant one_ask: forall (e: eAsk, f: eAsk) :: inflight e && inflight f && e.who == f.who ==> e == f;
    invariant one_place: forall (r: Resource, j: int, k: int) ::
        place(r, j) && place(r, k) && j != k ==> r.waiting[j].who != r.waiting[k].who;
    invariant one_grant: forall (e: eGranted, f: eGranted, a: Actor) ::
        inflight e && inflight f && e targets a && f targets a ==> e == f;
    invariant leaving: forall (e: eLeave, a: Actor) :: inflight e && e targets a ==> a is Reading || a is Writing;
    invariant one_leave: forall (e: eLeave, f: eLeave, a: Actor) ::
        inflight e && inflight f && e targets a && f targets a ==> e == f;
    invariant stopping: forall (e: eStop) :: inflight e ==> e.who is Stopping;
    invariant stopped: forall (e: eStopped, a: Actor) :: inflight e && e targets a ==> a is Stopping;
    invariant stop_or_stopped: forall (e: eStop, f: eStopped) :: inflight e && inflight f ==> !(f targets e.who);
    invariant one_stop: forall (e: eStop, f: eStop) :: inflight e && inflight f && e.who == f.who ==> e == f;
    invariant one_stopped: forall (e: eStopped, f: eStopped, a: Actor) ::
        inflight e && inflight f && e targets a && f targets a ==> e == f;
}
// An actor let in is in the resource's set until the resource hears that it stopped
Lemma let_in {
    invariant granted_in: forall (r: Resource, e: eGranted, a: Actor) :: inflight e && e targets a ==>
        (e.op == READ && a in r.readers) || (e.op == WRITE && a in r.writers);
    invariant reading_in: forall (r: Resource, a: Actor) :: a is Reading ==> a in r.readers;
    invariant writing_in: forall (r: Resource, a: Actor) :: a is Writing ==> a in r.writers;
}
// Safety: no one reads while one writes, and one writes at a time; in the resource's sets, and among the actors
Theorem Safety {
    invariant exclusive: forall (r: Resource, a: machine, b: machine) :: !(a in r.readers && b in r.writers);
    invariant one_writer: forall (r: Resource, a: machine, b: machine) :: a in r.writers && b in r.writers ==> a == b;
    invariant actors_exclusive: forall (a: Actor, b: Actor) :: !(a is Reading && b is Writing);
    invariant actors_one_writer: forall (a: Actor, b: Actor) :: a is Writing && b is Writing ==> a == b;
}

// MC.cfg: INVARIANTS TypeOK Safety, for 3 actors; here any number. PROPERTY Liveness ([]<>) is PTst's spec Liveness.
Proof MC_cfg {
    prove TypeOK;
    prove one_at_a_time, let_in, Safety using TypeOK;
}

// APReadersWriters.cfg (Apalache): INVARIANT Safety
Proof APReadersWriters_cfg {
    prove TypeOK;
    prove one_at_a_time, let_in, Safety using TypeOK;
}

// ReadersWriters_proof.tla: theorems TypeCorrect (TypeOK) and SafetyCorrect (Safety)
Proof ReadersWriters_proof {
    prove TypeOK;
    prove one_at_a_time, let_in, Safety using TypeOK;
}
