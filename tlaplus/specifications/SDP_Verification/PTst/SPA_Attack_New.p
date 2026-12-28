// SDP_Attack_New_Solution_Spec/MC.cfg's world: MC.tla's constants, the attacker behind the user's NAT. Its INVARIANTs are
// spec Safety; each PROPERTY, <>[] of a state, is a spec hot until that state is reached, asserting what must hold in it
// from then on
// check: exhaustive max-steps=300 ints=0..65536
// not reached: Attacker.Listen on eSynAck do (no segment of the attacker's passes the firewall: the fix)

init-condition clientIP() == 11 && loginID() == 1 && key() == 44 && svrIP() == 22 && svrPort() == 80;
init-condition attackerIP() == 11 && userBase() == 1024 && attackerBase() == 2024;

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

// SPASafeLaw and DataAccessSafeLaw
spec Safety observes eAccepted, eLink {
    start state Watching {
        on eAccepted do (m: (spa: tSpa)) {
            assert !m.spa.attacker, "SPASafeLaw";
        }
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            assert !(m.from == attacker() && m.established), "DataAccessSafeLaw";
        }
    }
}

// SPA_AvailableProperty: the controller takes the user's SPA, only it, and the firewall gets its rule
spec Available observes eAccepted, eRuleAdded {
    var accepted: bool;
    start hot state Waiting {
        on eAccepted do (m: (spa: tSpa)) {
            assert m.spa == userSpa(), "an SPA not the user's accepted";
            accepted = true;
        }
        on eRuleAdded do (m: (rule: tTuple)) {
            assert accepted && m.rule == userLink(), "a rule for no SPA of the user's";
            goto Done;
        }
    }
    cold state Done {
        on eAccepted do (m: (spa: tSpa)) {
            assert false, "a second SPA accepted";
        }
        on eRuleAdded do (m: (rule: tTuple)) {
            assert false, "a second rule";
        }
    }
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

// UserAccessAvailProperty: the user's link is established at both ends, under the firewall's 4-tuple rule
spec UserAccess observes eLink, eTcb, eRuleAdded {
    var ruled: bool;
    var client: bool;
    var tcb: bool;
    start hot state Connecting {
        on eRuleAdded do (m: (rule: tTuple)) {
            ruled = ruled || m.rule == userLink();
        }
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            if (m.from == user() && m.established) {
                assert m.link == userLink() && ruled, "established with no rule";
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
        ignore eLink, eTcb, eRuleAdded;
    }
    fun Check() {
        if (client && tcb) {
            goto Connected;
        }
    }
}

// SvrHidenProperty: the server never opens a link for the attacker, and the links it opens get established
spec SvrHiden observes eTcb, eLink {
    var open: int;
    start cold state Hidden {
        on eTcb do (m: (link: tTuple, tcb: tTcb)) {
            Tcb(m.tcb);
        }
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            assert !(m.from == attacker() && m.established), "the attacker reached the server";
        }
    }
    hot state Opening {
        on eTcb do (m: (link: tTuple, tcb: tTcb)) {
            Tcb(m.tcb);
        }
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            assert !(m.from == attacker() && m.established), "the attacker reached the server";
        }
    }
    fun Tcb(t: tTcb) {
        assert t.from != attacker(), "a TCB for the attacker";
        if (t.established) {
            open = open - 1;
        } else {
            open = open + 1;
        }
        if (open == 0) {
            goto Hidden;
        }
        goto Opening;
    }
}

// FwRuleConsistentProperty: one rule, the one the user's SPA names, and none aged
spec FwRuleConsistent observes eRuleAdded {
    start hot state Waiting {
        on eRuleAdded do (m: (rule: tTuple)) {
            assert m.rule == userLink(), "a rule no SPA of the user's names";
            goto Done;
        }
    }
    cold state Done {
        on eRuleAdded do (m: (rule: tTuple)) {
            assert false, "two rules for one SPA";
        }
    }
}

// FwCorrectProperty: an endpoint's link established at the first try had nothing dropped; any other has
spec FwCorrect observes eLink, eDropped {
    var clean: set[tTuple];       // established at the first try
    var pending: set[tTuple];     // owed a drop
    var dropped: set[tTuple];
    start cold state Correct {
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            Link(m.link, m.established, m.retrans);
        }
        on eDropped do (m: (seg: tSeg)) {
            Drop(TupleOf(m.seg));
        }
    }
    hot state Owed {
        on eLink do (m: (from: machine, link: tTuple, established: bool, retrans: bool)) {
            Link(m.link, m.established, m.retrans);
        }
        on eDropped do (m: (seg: tSeg)) {
            Drop(TupleOf(m.seg));
        }
    }
    fun Link(l: tTuple, established: bool, retrans: bool) {
        if (established && !retrans) {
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

test tcMC [main=MC]: assert Safety, Available, AntiDos, UserAccess, SvrHiden, FwRuleConsistent, FwCorrect in
    { MC, Wire, Controller, Firewall, Server, Attacker, User };
