// SchedulingAllocator.tla as P: SimpleAllocator.p's allocator and clients, the allocator now with TLA's schedule. A
// client step is a request the allocator serves in one step, the client waiting for its answer: Request(c, S) is
// eRequest, Return(c, S) eReturn. Allocate(c, S) and Schedule are the allocator's own steps (eAllocate,
// eSchedule); it tells c of an allocation with eGrant. The guards on the allocator's state are asserts where it serves a request. TLA's
// sched is each scheduled client's place in line: Drop keeps the order of the rest, so places only grow, and a client
// earlier in sched has a smaller place. P differs: Allocate and Return move one resource a step, and Schedule appends
// one client a step, in any order. Each TLA step splits into steps it allows one by one (an Allocate's S is a single
// resource, given to the first scheduled client asking for it), so the same states are reachable. The spec Simple is
// AllocatorRefinement.tla's SimpleAllocator, told of each step by the allocator's answers and grants.

event eRequest: (c: Client, S: set[int]);
event eRequested: (c: Client, S: set[int]);
event eReturn: (c: Client, r: int);
event eReturned: (c: Client, r: int);
event eGrant: (c: Client, r: int);
event eAllocate; // the allocator's own steps
event eSchedule;
event eTry;      // a client's own step: request, or return

pure resources(): int; // Resources are 0 .. resources() - 1
pure allocator(): machine;
init-condition allocator() is Allocator;
init-condition forall (a: Allocator) :: a == allocator();

machine Allocator {
    var unsat: map[machine, set[int]];
    var alloc: map[machine, set[int]];
    var taken: set[int];          // the resources not available
    var queued: set[machine];     // Range(sched)
    var place: map[machine, int]; // sched, as each one's place in line
    var next: int;                // the place the next one scheduled gets

    start state Start {
        entry {
            send this, eSchedule;
            send this, eAllocate;
            goto Serving;
        }
    }
    state Serving {
        on eRequest do (m: (c: Client, S: set[int])) {
            assert !(m.c in unsat) || (sizeof(unsat[m.c]) == 0 && sizeof(alloc[m.c]) == 0), "unsat or alloc not empty";
            unsat[m.c] = m.S;
            if (!(m.c in alloc)) {
                alloc[m.c] = default(set[int]);
            }
            send m.c, eRequested, (c = m.c, S = m.S);
        }
        on eReturn do (m: (c: Client, r: int)) {
            assert m.c in alloc && m.r in alloc[m.c], "returns what it doesn't hold";
            alloc[m.c] -= (m.r);
            taken -= (m.r);
            send m.c, eReturned, (c = m.c, r = m.r);
        }
        // Schedule, one client of toSchedule
        on eSchedule do {
            var c: machine;
            if (sizeof(unsat) > 0) {
                c = choose(unsat);
                if (sizeof(unsat[c]) > 0 && !(c in queued)) {
                    queued += (c);
                    place[c] = next;
                    next = next + 1;
                }
            }
            send this, eSchedule;
        }
        // Allocate(c, {r}): r available and in unsat[c], c scheduled and nobody before it asking for r
        on eAllocate do {
            var c: machine;
            var d: machine;
            var r: int;
            var first: bool;
            var asked: set[machine];
            if (sizeof(queued) > 0) {
                c = choose(queued);
                r = choose(unsat[c]);
                first = true;
                foreach (d in queued)
                    invariant forall (x: machine) :: x in asked ==> x in queued;
                    invariant first ==> forall (x: machine) :: x in asked && place[x] < place[c] ==> !(r in unsat[x]);
                {
                    if (place[d] < place[c] && r in unsat[d]) {
                        first = false;
                    }
                    asked += (d);
                }
                if (asked == queued && first && !(r in taken)) {
                    unsat[c] -= (r);
                    alloc[c] += (r);
                    taken += (r);
                    if (sizeof(unsat[c]) == 0) {
                        queued -= (c);
                        place -= (c);
                    }
                    send c, eGrant, (c = c as Client, r = r);
                }
            }
            send this, eAllocate;
        }
    }
}
init-condition forall (a: Allocator) :: a.unsat == default(map[machine, set[int]]) &&
    a.alloc == default(map[machine, set[int]]) && a.taken == default(set[int]) &&
    a.queued == default(set[machine]) && a.place == default(map[machine, int]) && a.next == 0;

machine Client {
    var wanted: set[int];  // unsat[c] and the grants on their way
    var holding: set[int]; // alloc[c] but for the grants on their way and the return being served

    start state Start {
        entry {
            send this, eTry;
            goto Idle;
        }
    }
    // Request(c, S), any S not empty
    state Idle {
        on eTry do {
            var r: int;
            var S: set[int];
            while (r < resources()) {
                if ($) {
                    S += (r);
                }
                r = r + 1;
            }
            if (sizeof(S) == 0) {
                send this, eTry;
                return;
            }
            wanted = S;
            send allocator(), eRequest, (c = this, S = S);
            goto Requesting;
        }
    }
    state Requesting {
        defer eGrant;
        on eRequested do (m: (c: Client, S: set[int])) {
            send this, eTry;
            goto Using;
        }
    }
    // Return(c, {r}) for any r it holds, until it holds nothing and wants nothing
    state Using {
        on eGrant do (m: (c: Client, r: int)) { Grant(m.r); }
        on eTry do {
            var r: int;
            if (sizeof(holding) > 0 && $) {
                r = choose(holding);
                holding -= (r);
                send allocator(), eReturn, (c = this, r = r);
                goto Returning;
            }
            send this, eTry;
            if (sizeof(holding) == 0 && sizeof(wanted) == 0) {
                goto Idle;
            }
        }
    }
    state Returning {
        on eGrant do (m: (c: Client, r: int)) { Grant(m.r); }
        on eReturned do (m: (c: Client, r: int)) {
            send this, eTry;
            goto Using;
        }
    }

    fun Grant(r: int) {
        holding += (r);
        wanted -= (r);
    }
}
init-condition forall (c: Client) :: c.wanted == default(set[int]) && c.holding == default(set[int]);

// AllocatorRefinement.tla: the allocator's steps are SimpleAllocator's
spec Simple observes eRequested, eGrant, eReturned {
    var unsat: map[machine, set[int]];
    var alloc: map[machine, set[int]];
    var taken: set[int];
    start state Watching {
        on eRequested do (m: (c: Client, S: set[int])) {
            assert sizeof(m.S) > 0, "requests nothing";
            assert !(m.c in unsat) || (sizeof(unsat[m.c]) == 0 && sizeof(alloc[m.c]) == 0), "Request(c, S) not enabled";
            unsat[m.c] = m.S;
            if (!(m.c in alloc)) {
                alloc[m.c] = default(set[int]);
            }
        }
        on eGrant do (m: (c: Client, r: int)) {
            assert m.c in unsat && m.r in unsat[m.c] && !(m.r in taken), "Allocate(c, S) not enabled";
            unsat[m.c] -= (m.r);
            alloc[m.c] += (m.r);
            taken += (m.r);
        }
        on eReturned do (m: (c: Client, r: int)) {
            assert m.c in alloc && m.r in alloc[m.c], "Return(c, S) not enabled";
            alloc[m.c] -= (m.r);
            taken -= (m.r);
        }
    }
}
init-condition Simple.unsat == default(map[machine, set[int]]) && Simple.alloc == default(map[machine, set[int]]) &&
    Simple.taken == default(set[int]);

// what c holds by the allocator's account: in its hands, granted on the way, or returned on the way
pure held(c: Client, r: int): bool = r in c.holding || (exists (g: eGrant) :: inflight g && g targets c && g.r == r) ||
    (exists (e: eReturn) :: inflight e && e.c == c && e.r == r);

// Requests and returns go to the one allocator, answers and grants to clients; each has one own step on its way
Lemma routing {
    invariant one_allocator: forall (a: Allocator) :: a == allocator();
    invariant allocator_is: allocator() is Allocator;
    invariant request_to: forall (e: eRequest, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant return_to: forall (e: eReturn, m: machine) :: sent e && e targets m ==>
        m == allocator() && e.c is Client;
    invariant to_clients: forall (e: event, m: machine) :: sent e && e targets m &&
        (e is eRequested || e is eReturned || e is eGrant || e is eTry) ==> m is Client;
    invariant answer_to: forall (e: eReturned, m: machine) :: sent e && e targets m ==> m == e.c;
    invariant grant_to: forall (e: eGrant, m: machine) :: sent e && e targets m ==> m == e.c;
    invariant own_to: forall (e: event, m: machine) :: sent e && e targets m && (e is eAllocate || e is eSchedule) ==>
        m == allocator();
    invariant one_allocate: forall (e: eAllocate, f: eAllocate) :: inflight e && inflight f ==> e == f;
    invariant one_schedule: forall (e: eSchedule, f: eSchedule) :: inflight e && inflight f ==> e == f;
    invariant own_serving: forall (e: event, a: Allocator) :: inflight e && (e is eAllocate || e is eSchedule) ==>
        a is Serving;
    invariant starting: forall (a: Allocator, c: machine) :: a is Start ==> !(c in a.alloc) && !(c in a.unsat) &&
        !(c in a.queued);
    invariant try_one: forall (e: eTry, f: eTry, c: Client) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
    invariant try_when: forall (e: eTry, c: Client) :: inflight e && e targets c ==> c is Idle || c is Using;
}
// A client has one request or return at the allocator at a time, and waits for its answer
Lemma one_at_a_time {
    invariant request_from: forall (e: eRequest) :: inflight e ==> e.c is Requesting && e.c.wanted == e.S &&
        sizeof(e.S) > 0;
    invariant requested: forall (e: eRequested, c: Client) :: inflight e && e targets c ==> c is Requesting;
    invariant request_one: forall (e: eRequest, f: eRequest) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant requested_one: forall (e: eRequested, f: eRequested, c: Client) :: inflight e && inflight f &&
        e targets c && f targets c ==> e == f;
    invariant not_both: forall (e: eRequest, f: eRequested) :: inflight e && inflight f ==> !(f targets e.c);
    invariant waiting: forall (c: Client) :: c is Requesting ==> (exists (e: eRequest) :: inflight e && e.c == c) ||
        (exists (e: eRequested) :: inflight e && e targets c);
    invariant return_from: forall (e: eReturn) :: inflight e ==> e.c is Returning;
    invariant returned: forall (e: eReturned, c: Client) :: inflight e && e targets c ==> c is Returning;
    invariant return_one: forall (e: eReturn, f: eReturn) :: inflight e && inflight f && e.c == f.c ==> e == f;
    invariant returned_one: forall (e: eReturned, f: eReturned, c: Client) :: inflight e && inflight f &&
        e targets c && f targets c ==> e == f;
    invariant not_both_returns: forall (e: eReturn, f: eReturned) :: inflight e && inflight f ==> !(f targets e.c);
}
// The allocator's unsat and alloc are what the client was told, give or take messages on their way
Lemma accounts {
    invariant same_keys: forall (a: Allocator, c: machine) :: c in a.unsat == c in a.alloc;
    invariant clients: forall (a: Allocator, c: machine) :: c in a.alloc ==> c is Client;
    invariant alloc_held: forall (a: Allocator, c: Client, r: int) :: c in a.alloc && r in a.alloc[c] ==> held(c, r);
    invariant held_alloc: forall (a: Allocator, c: Client, r: int) :: held(c, r) ==> c in a.alloc && r in a.alloc[c];
    invariant grant_wanted: forall (g: eGrant, c: Client) :: inflight g && g targets c ==> g.r in c.wanted &&
        !(g.r in c.holding);
    invariant unsat_wanted: forall (a: Allocator, c: Client, r: int) :: c in a.unsat && r in a.unsat[c] ==>
        r in c.wanted;
    invariant unsat_not_granted: forall (a: Allocator, g: eGrant, c: Client) :: inflight g && g targets c &&
        c in a.unsat ==> !(g.r in a.unsat[c]);
    invariant idle_clean: forall (c: Client) :: (c is Start || c is Idle) ==>
        sizeof(c.wanted) == 0 && sizeof(c.holding) == 0;
    invariant requesting: forall (c: Client) :: c is Requesting ==> sizeof(c.holding) == 0;
    invariant request_clean: forall (a: Allocator, e: eRequest) :: inflight e && e.c in a.unsat ==>
        sizeof(a.unsat[e.c]) == 0 && sizeof(a.alloc[e.c]) == 0;
    invariant returning: forall (e: eReturn) :: inflight e ==> !(e.r in e.c.holding);
    // a resource c holds by the allocator's account is in one place
    invariant grant_one: forall (g: eGrant, h: eGrant, c: Client) :: inflight g && inflight h && g targets c &&
        h targets c && g.r == h.r ==> g == h;
    invariant grant_not_returned: forall (g: eGrant, e: eReturn) :: inflight g && inflight e && g targets e.c ==>
        g.r != e.r;
}
// taken is what alloc holds, and a client's unsat and alloc don't meet
Theorem Available {
    invariant taken: forall (a: Allocator, c: machine, r: int) :: c in a.alloc && r in a.alloc[c] ==> r in a.taken;
    invariant taken_alloc: forall (a: Allocator, r: int) :: r in a.taken ==>
        exists (c: machine) :: c in a.alloc && r in a.alloc[c];
    invariant unsat_unheld: forall (a: Allocator, c: machine, r: int) :: c in a.unsat && r in a.unsat[c] ==>
        !(r in a.alloc[c]);
}
Theorem ResourceMutex {
    invariant mutex: forall (a: Allocator, c: machine, d: machine, r: int) :: c != d && c in a.alloc && d in a.alloc &&
        r in a.alloc[c] ==> !(r in a.alloc[d]);
}
// The schedule: its clients, their places, and that an unscheduled client asking for resources holds none
Lemma schedule {
    invariant queued_place: forall (a: Allocator, c: machine) :: c in a.queued == c in a.place;
    invariant queued_unsat: forall (a: Allocator, c: machine) :: c in a.queued ==> c in a.unsat;
    invariant places: forall (a: Allocator, c: machine, d: machine) :: c in a.queued && d in a.queued && c != d ==>
        a.place[c] != a.place[d];
    invariant before_next: forall (a: Allocator, c: machine) :: c in a.queued ==> a.place[c] < a.next;
    invariant unscheduled: forall (a: Allocator, c: machine) :: c in a.unsat && !(c in a.queued) &&
        sizeof(a.unsat[c]) > 0 ==> sizeof(a.alloc[c]) == 0;
}
// AllocatorInvariant. Its second conjunct, that a client in toSchedule asks for something, is toSchedule's definition.
Theorem AllocatorInvariant {
    invariant scheduled_ask: forall (a: Allocator, c: machine) :: c in a.queued ==> sizeof(a.unsat[c]) > 0;
    invariant earlier_unheld: forall (a: Allocator, c: machine, d: machine, r: int) :: c in a.queued &&
        d in a.queued && a.place[d] < a.place[c] && r in a.alloc[c] ==> !(r in a.unsat[d]);
    invariant prev_resources: forall (a: Allocator, c: machine, r: int) :: c in a.queued && r in a.unsat[c] ==>
        !(r in a.taken) ||
        (exists (d: machine) :: d in a.queued && a.place[d] < a.place[c] && (r in a.unsat[d] || r in a.alloc[d])) ||
        (exists (e: machine) :: e in a.alloc && !(e in a.queued) && r in a.alloc[e]);
}
// Simple's state is the allocator's
Theorem Refinement {
    invariant same_unsat: forall (a: Allocator) :: Simple.unsat == a.unsat;
    invariant same_alloc: forall (a: Allocator) :: Simple.alloc == a.alloc;
    invariant same_taken: forall (a: Allocator) :: Simple.taken == a.taken;
    invariant answered: forall (a: Allocator, e: eRequested) :: inflight e ==> sizeof(e.S) > 0;
}

// SchedulingAllocator.cfg: INVARIANTS TypeInvariant ResourceMutex AllocatorInvariant, for 3 clients and 2 resources;
// here any. TypeInvariant is P's typing; PROPERTIES ClientsWillReturn, ClientsWillObtain and InfOftenSatisfied are
// PTst's specs.
Proof SchedulingAllocator_cfg {
    // one command: Simple's asserts are checked in each
    prove routing, one_at_a_time, accounts, Available, ResourceMutex, schedule, AllocatorInvariant, Refinement;
}

// SchedulingAllocator_proof.tla: THEOREM TypeCorrect is P's typing, THEOREM Mutex is ResourceMutex
Proof SchedulingAllocator_proof {
    prove routing, one_at_a_time, accounts, Available, ResourceMutex, schedule, AllocatorInvariant, Refinement;
}

// AllocatorRefinement.cfg: PROPERTY SimpleAllocator, Allocator => SimpleAllocator: each step is one Simple allows.
// SimpleAllocator's fairness is a liveness property: PTst's specs.
Proof AllocatorRefinement_cfg {
    prove routing, one_at_a_time, accounts, Available, ResourceMutex, schedule, AllocatorInvariant, Refinement;
}
