// AsyncTerminationDetection.tla as one machine: not a distributed program but the abstract spec EWD998 refines, whose
// DetectTermination reads every node and message at once. Async holds TLA's variables: active as the set of active
// nodes, pending as a map holding only the nodes with messages pending. Each eStep it sends itself is one of TLA's
// actions, among those enabled. Init takes a step per node 0 .. N-1, setting it active or not. Once all are inactive
// with none pending only DetectTermination is enabled, so it is taken (WF), and nothing after it. quiet (terminated at
// some point) is a history variable for Quiescence. No StateConstraint: proofs take any count. Announcements are for
// PTst.

event eStep;
event eActive: (n: int);   // node n is active at Init
event eIdle: (n: int);     // Terminate(n)
event eSent: (n: int);     // SendMsg(_, n)
event eReceived: (n: int); // RcvMsg(n), making n active
event eStarted;            // Init done
event eDetected;

pure N(): int;
init-condition N() >= 1;
pure node(i: int): bool = 0 <= i && i < N();

machine Async {
    var nodes: set[int]; // Node, those below k during Init
    var active: set[int];
    var pending: map[int, int];
    var terminationDetected: bool;
    var quiet: bool;
    var k: int;

    start state Start {
        entry {
            nodes = default(set[int]);
            active = default(set[int]);
            pending = default(map[int, int]);
            terminationDetected = false;
            quiet = false;
            k = 0;
            send this, eStep;
            goto Init;
        }
    }
    // Init: any node active, none pending; termination detected, maybe, if none is active
    state Init {
        on eStep do {
            if (k < N()) {
                nodes += (k);
                if ($) {
                    active += (k);
                    announce eActive, (n = k,);
                }
                k = k + 1;
                send this, eStep;
            } else {
                announce eStarted;
                Settle($);
                send this, eStep;
                goto Running;
            }
        }
    }
    state Running {
        on eStep do {
            var i: int;
            var j: int;
            if (sizeof(active) == 0 && sizeof(pending) == 0) { // DetectTermination
                Settle(true);
                goto Done;
            }
            if (sizeof(active) == 0 || (sizeof(pending) > 0 && $)) { // RcvMsg(i)
                i = choose(keys(pending));
                if (pending[i] == 1) {
                    pending -= (i);
                } else {
                    pending[i] = pending[i] - 1;
                }
                active += (i);
                announce eReceived, (n = i,);
            } else {
                i = choose(active);
                if ($) { // Terminate(i), maybe detecting termination
                    active -= (i);
                    announce eIdle, (n = i,);
                    Settle($);
                } else { // SendMsg(i, j)
                    j = choose(nodes);
                    if (j in pending) {
                        pending[j] = pending[j] + 1;
                    } else {
                        pending[j] = 1;
                    }
                    announce eSent, (n = j,);
                }
            }
            send this, eStep;
        }
    }
    state Done {}

    // terminated: quiet, and termination detected if detect
    fun Settle(detect: bool) {
        if (sizeof(active) == 0 && sizeof(pending) == 0) {
            quiet = true;
            if (detect && !terminationDetected) {
                terminationDetected = true;
                announce eDetected;
            }
        }
    }
}

// N \in Nat \ {0}
Lemma constants {
    invariant n_positive: N() >= 1;
}
// TypeOK: active is a set of nodes, pending counts messages to nodes; one eStep at a time, none once detected
Theorem TypeOK {
    invariant init_k: forall (s: Async, i: int) :: s is Init ==> 0 <= s.k && s.k <= N() &&
        (i in s.nodes == (0 <= i && i < s.k)) && sizeof(s.pending) == 0 && !s.terminationDetected && !s.quiet;
    invariant nodes: forall (s: Async, i: int) :: (s is Running || s is Done) ==> (i in s.nodes == node(i));
    invariant active: forall (s: Async, i: int) :: !(s is Start) && i in s.active ==> i in s.nodes;
    invariant pending: forall (s: Async, i: int) :: !(s is Start) && i in s.pending ==> i in s.nodes &&
        s.pending[i] > 0;
    invariant step_to: forall (e: eStep, m: machine) :: inflight e && e targets m ==> m is Async && !(m is Start) &&
        !(m is Done);
    invariant one_step: forall (e: eStep, f: eStep, m: machine) :: inflight e && inflight f && e targets m &&
        f targets m ==> e == f;
    invariant done: forall (s: Async) :: s is Done ==> s.terminationDetected && sizeof(s.active) == 0 &&
        sizeof(s.pending) == 0;
}
// Safe: termination is detected only once all nodes are inactive, with no message pending
Theorem Safe {
    invariant detected: forall (s: Async) :: !(s is Start) && s.terminationDetected ==> sizeof(s.active) == 0 &&
        sizeof(s.pending) == 0;
}
// Quiescence == [](terminated => []terminated): once terminated, still so
Theorem Quiescence {
    invariant quiescence: forall (s: Async) :: !(s is Start) && s.quiet ==> sizeof(s.active) == 0 &&
        sizeof(s.pending) == 0;
}

// AsyncTerminationDetection.cfg: INVARIANTS TypeOK Safe, for N = 4 and at most 3 messages pending a node; here any N
// and count. PROPERTIES Quiescence, proved too, and Live (terminated ~> terminationDetected) are PTst's spec Detection.
Proof AsyncTerminationDetection_cfg {
    prove constants, TypeOK, Safe, Quiescence;
}
// AsyncTerminationDetection_proof.tla: TypeCorrect, Safety and Stability (Quiescence) as above; Liveness is PTst's
Proof AsyncTerminationDetection_proof {
    prove constants, TypeOK, Safe, Quiescence;
}
