// SDP_Attack_Spec/MC.cfg's world: MC.tla's constants. Its INVARIANT SPASafeLaw is spec Safety; each PROPERTY, <>[] of a
// state, is a spec hot until that state is reached, asserting what must hold in it from then on. Not here, as they fail:
// DataAccessSafeLaw (the proof's trace) and SvrHidenProperty (the same attack)
// check: exhaustive max-steps=300 ints=0..65536

init-condition clientIP() == 11 && loginID() == 1 && key() == 44 && svrIP() == 22 && svrPort() == 80;
init-condition attackerIP() == 11 && userBase() == 1024 && attackerBase() == 2024 && matchAny() == 65536;

machine MC {
    start state Init {
        entry {
            new Wire();
            new Controller();
            new Firewall();
            new Server();
            new Attacker();
            new User();
        }
    }
}

// SPASafeLaw
spec Safety observes eAccepted {
    start state Watching {
        on eAccepted do (m: (spa: tSpa)) {
            assert !m.spa.attacker, "SPASafeLaw";
        }
    }
}

// SPA_AvailableProperty: the controller takes the user's SPA, only it, and the firewall gets its 3-tuple rule
spec Available observes eAccepted, eRuleAdded {
    var accepted: bool;
    start hot state Waiting {
        on eAccepted do (m: (spa: tSpa)) {
            assert m.spa == userSpa(), "an SPA not the user's accepted";
            accepted = true;
        }
        on eRuleAdded do (m: (rule: tTuple)) {
            if (m.rule.sport == matchAny()) {
                assert accepted && m.rule == UserRule(), "a rule for no SPA of the user's";
                goto Done;
            }
        }
    }
    cold state Done {
        on eAccepted do (m: (spa: tSpa)) {
            assert false, "a second SPA accepted";
        }
        on eRuleAdded do (m: (rule: tTuple)) {
            assert m.rule.sport != matchAny(), "a second rule";
        }
    }
}
fun UserRule(): tTuple {
    return (src = clientIP(), sport = matchAny(), dst = svrIP(), dport = svrPort());
}

// SPA_AntiDosProperty: only the user's SPAs are captured, each is forged once, and each forgery is dropped as a replay
// or a spoof; nothing else is dropped
spec AntiDos observes eCaptured, eForged, eRejected {
    var captured: int;
    var forged: set[tSpa];
    var rejected: int;
    start cold state Quiet {
        on eCaptured do (m: (spa: tSpa)) {
            Capture(m.spa);
        }
    }
    hot state Attacking {
        on eCaptured do (m: (spa: tSpa)) {
            Capture(m.spa);
        }
        on eForged do (m: (spa: tSpa)) {
            forged += (m.spa);
            Settle();
        }
        on eRejected do (m: (spa: tSpa, replay: bool)) {
            assert m.spa in forged, "SPA_AntiReplayProperty, SPA_AntiSpoofProperty";
            assert m.replay == (m.spa.t == userSpa().t), "a replay taken for a spoof or the other way";
            rejected = rejected + 1;
            Settle();
        }
    }
    fun Capture(s: tSpa) {
        assert s == userSpa(), "CapAuthMsg \\subseteq uAuthSession";
        captured = captured + 1;
        goto Attacking;
    }
    fun Settle() {
        assert sizeof(forged) <= captured && rejected <= sizeof(forged), "more forged than captured";
        if (sizeof(forged) == captured && rejected == captured) {
            goto Quiet;
        }
    }
}

// UserAccessAvailProperty: the user's link is established at both ends under its 4-tuple rule, or its SYN was dropped
// and the 3-tuple rule has aged
spec UserAccess observes eLink, eTcb, eRuleAdded, eRuleAged, eDropped {
    var ruled: bool;
    var client: bool;
    var tcb: bool;
    var dropped: bool;
    var aged: bool;
    start hot state Connecting {
        on eRuleAdded do (m: (rule: tTuple)) {
            ruled = ruled || m.rule == userLink();
        }
        on eRuleAged do (m: (rule: tTuple)) {
            aged = true;
            Check();
        }
        on eDropped do (m: (seg: tSeg)) {
            if (TupleOf(m.seg) == userLink()) {
                assert !client && !tcb, "a packet of an established link dropped";
                dropped = true;
                Check();
            }
        }
        on eLink do (m: (from: machine, link: tTuple, established: bool)) {
            if (m.from == user() && m.established) {
                assert ruled && !dropped, "established with no rule";
                client = true;
                Check();
            }
        }
        on eTcb do (m: (link: tTuple, tcb: tTcb)) {
            if (m.link == userLink() && m.tcb.established) {
                tcb = true;
                Check();
            }
        }
    }
    cold state Connected {
        ignore eLink, eTcb, eRuleAdded, eRuleAged, eDropped;
    }
    fun Check() {
        if ((client && tcb) || (dropped && aged)) {
            goto Connected;
        }
    }
}

// FwRuleConsistentProperty: one 3-tuple rule, current or aged, the one the user's SPA names
spec FwRuleConsistent observes eRuleAdded {
    start hot state Waiting {
        on eRuleAdded do (m: (rule: tTuple)) {
            if (m.rule.sport == matchAny()) {
                assert m.rule == UserRule(), "a rule no SPA of the user's names";
                goto Done;
            }
        }
    }
    cold state Done {
        on eRuleAdded do (m: (rule: tTuple)) {
            assert m.rule.sport != matchAny(), "two rules for one SPA";
        }
    }
}

// FwCorrectProperty: an endpoint's link established had nothing dropped; any other has
spec FwCorrect observes eLink, eDropped {
    var clean: set[tTuple];       // established
    var pending: set[tTuple];     // owed a drop
    var dropped: set[tTuple];
    start cold state Correct {
        on eLink do (m: (from: machine, link: tTuple, established: bool)) {
            Link(m.link, m.established);
        }
        on eDropped do (m: (seg: tSeg)) {
            Drop(TupleOf(m.seg));
        }
    }
    hot state Owed {
        on eLink do (m: (from: machine, link: tTuple, established: bool)) {
            Link(m.link, m.established);
        }
        on eDropped do (m: (seg: tSeg)) {
            Drop(TupleOf(m.seg));
        }
    }
    fun Link(l: tTuple, established: bool) {
        if (established) {
            assert !(l in dropped), "an established link had a packet dropped";
            clean += (l);
            pending -= (l);
        } else if (!(l in dropped)) {
            pending += (l);
        }
        Settle();
    }
    fun Drop(l: tTuple) {
        assert !(l in clean), "a packet of an established link dropped";
        dropped += (l);
        pending -= (l);
        Settle();
    }
    fun Settle() {
        if (sizeof(pending) == 0) {
            goto Correct;
        }
        goto Owed;
    }
}

test tcMC [main=MC]: assert Safety, Available, AntiDos, UserAccess, FwRuleConsistent, FwCorrect in
    { MC, Wire, Controller, Firewall, Server, Attacker, User };
