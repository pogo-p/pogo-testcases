// VoucherIssue.tla as P: two-phase commit, the voucher transaction provider (VTP) its manager. TLA's hState, iState
// and vtpState are the P states of the Holder, Issuer and VTP machines, vState and vlcState a Voucher's state and lc,
// msgs the events between them; vtpIPrepared is the VTP's two sets. Spontaneous steps are events a machine sends
// itself: a participant's eChoose (prepare or abort) and the VTP's eTimeout (VTPAbort).
// P differs: a participant takes the decision in Prepared, where upstream's guard hState[h] = "waiting" leaves it
// stuck and holding and issued unreachable (a waiting one still takes eAbort); the "all vouchers phantom" guards are
// what a participant can't see and are dropped (no one issues after the VTP is done). VTPIssue's voucher is told
// eValidate. Any number of holders, issuers and vouchers.

enum LC { INIT, WORKING, DONE }

event ePrepared: (p: machine);
event eIssue;    // the VTP's decision to issue
event eAbort;
event eValidate; // vState[v]' = "valid"
event eTimeout;  // the VTP's own: give up
event eChoose;   // a participant's own: prepare or abort
event eOutcome: (p: machine, commit: bool); // a participant's end, told to PTst's specs
event eVoucher: (v: machine, before: int, after: int); // a voucher's step, for VSpec: 0 phantom, 1 valid

pure vtp(): machine;
pure holders(): set[machine];
pure issuers(): set[machine];
pure vouchers(): set[machine];
init-condition vtp() is VTP;
init-condition forall (t1: VTP, t2: VTP) :: t1 == t2;
init-condition forall (m: machine) :: m in holders() == m is Holder;
init-condition forall (m: machine) :: m in issuers() == m is Issuer;
init-condition forall (m: machine) :: m in vouchers() == m is Voucher;
init-condition exists (v: Voucher) :: v in vouchers();
init-condition forall (t: VTP) :: t.hPrepared == default(set[machine]) && t.iPrepared == default(set[machine]);
init-condition forall (v: Voucher) :: v.lc == INIT;

machine VTP {
    var hPrepared: set[machine];
    var iPrepared: set[machine];

    start state Start {
        entry {
            hPrepared = default(set[machine]);
            iPrepared = default(set[machine]);
            send this, eTimeout;
            goto Init;
        }
    }
    state Init {
        on ePrepared do (m: (p: machine)) { // VTPRcvPrepared, then VTPIssue once all prepared
            var v: machine;
            if (m.p in holders()) {
                hPrepared += (m.p);
            } else {
                iPrepared += (m.p);
            }
            if (hPrepared == holders() && iPrepared == issuers()) {
                v = choose(vouchers());
                Tell(true);
                send v, eValidate;
                goto VTPIssued;
            }
        }
        on eTimeout do { // VTPAbort, or wait
            if ($) {
                Tell(false);
                goto VTPAborted;
            }
            send this, eTimeout;
        }
    }
    state VTPIssued { ignore ePrepared, eTimeout; }
    state VTPAborted { ignore ePrepared; }

    fun Tell(commit: bool) {
        var p: machine;
        foreach (p in holders())
            invariant forall new (e: event) :: (commit && e is eIssue) || (!commit && e is eAbort);
            invariant forall new (e: eIssue) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
        {
            if (commit) {
                send p, eIssue;
            } else {
                send p, eAbort;
            }
        }
        foreach (p in issuers())
            invariant forall new (e: event) :: (commit && e is eIssue) || (!commit && e is eAbort);
            invariant forall new (e: eIssue) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
        {
            if (commit) {
                send p, eIssue;
            } else {
                send p, eAbort;
            }
        }
    }
}

machine Holder {
    start state Start {
        entry {
            send this, eChoose;
            goto Waiting;
        }
    }
    state Waiting {
        on eChoose do { // HPrepare or HChooseToAbort, or wait
            if ($) {
                send vtp(), ePrepared, (p = this,);
                goto Prepared;
            } else if ($) {
                goto Aborted;
            }
            send this, eChoose;
        }
        on eAbort goto Aborted; // HRcvAbortMsg
    }
    state Prepared {
        on eIssue goto Holding; // HRcvIssueMsg
        on eAbort goto Aborted;
    }
    state Holding {
        entry { announce eOutcome, (p = this, commit = true); }
    }
    state Aborted {
        entry { announce eOutcome, (p = this, commit = false); }
        ignore eAbort, eChoose;
    }
}

machine Issuer {
    start state Start {
        entry {
            send this, eChoose;
            goto Waiting;
        }
    }
    state Waiting {
        on eChoose do { // IPrepare or IChooseToAbort, or wait
            if ($) {
                send vtp(), ePrepared, (p = this,);
                goto Prepared;
            } else if ($) {
                goto Aborted;
            }
            send this, eChoose;
        }
        on eAbort goto Aborted; // IRcvAbortMsg
    }
    state Prepared {
        on eIssue goto Issued; // IRcvIssueMsg
        on eAbort goto Aborted;
    }
    state Issued {
        entry { announce eOutcome, (p = this, commit = true); }
    }
    state Aborted {
        entry { announce eOutcome, (p = this, commit = false); }
        ignore eAbort, eChoose;
    }
}

machine Voucher {
    var lc: LC;

    start state Start {
        entry {
            lc = INIT;
            goto Phantom;
        }
    }
    state Phantom {
        on eValidate do {
            lc = WORKING;
            announce eVoucher, (v = this, before = 0, after = 1);
            goto Valid;
        }
    }
    state Valid { }
}

// VSpec: each voucher step is one VoucherLifeCycle allows (Issue: phantom to valid, once)
spec VSpec observes eVoucher {
    var vs: map[machine, int];
    start state Watching {
        on eVoucher do (m: (v: machine, before: int, after: int)) {
            assert !(m.v in vs) || vs[m.v] == m.before, "a voucher step from a state it isn't in";
            assert m.before == 0 && m.after == 1, "not a life-cycle step";
            vs[m.v] = m.after;
        }
    }
}
init-condition VSpec.vs == default(map[machine, int]);

Lemma setup {
    invariant vtp_is: vtp() is VTP;
    invariant one_vtp: forall (t1: VTP, t2: VTP) :: t1 == t2;
    invariant holders_are: forall (m: machine) :: m in holders() == m is Holder;
    invariant issuers_are: forall (m: machine) :: m in issuers() == m is Issuer;
    invariant vouchers_are: forall (m: machine) :: m in vouchers() == m is Voucher;
    invariant some_voucher: exists (v: Voucher) :: v in vouchers();
}
Lemma routing {
    invariant prepared_to: forall (e: ePrepared) :: sent e ==> e targets vtp() && (e.p is Holder || e.p is Issuer);
    invariant timeout_to: forall (e: eTimeout, m: machine) :: sent e && e targets m ==> m is VTP;
    invariant choose_to: forall (e: eChoose, m: machine) :: sent e && e targets m ==> m is Holder || m is Issuer;
    invariant issue_to: forall (e: eIssue, m: machine) :: sent e && e targets m ==> m is Holder || m is Issuer;
    invariant abort_to: forall (e: eAbort, m: machine) :: sent e && e targets m ==> m is Holder || m is Issuer;
    invariant validate_to: forall (e: eValidate, m: machine) :: sent e && e targets m ==> m is Voucher;
    invariant sets: forall (t: VTP, m: machine) :: !(t is Start) ==> (m in t.hPrepared ==> m is Holder) &&
        (m in t.iPrepared ==> m is Issuer);
}
// The decision: told only once taken, and taken to issue only when every participant prepared
Lemma decided {
    invariant issue_issued: forall (e: eIssue) :: sent e ==> vtp() is VTPIssued;
    invariant abort_aborted: forall (e: eAbort) :: sent e ==> vtp() is VTPAborted;
    invariant validate_issued: forall (e: eValidate) :: sent e ==> vtp() is VTPIssued;
    invariant holding: forall (h: Holder) :: h is Holding ==> vtp() is VTPIssued;
    invariant issued: forall (i: Issuer) :: i is Issued ==> vtp() is VTPIssued;
    invariant all_prepared: vtp() is VTPIssued ==> (forall (h: Holder) :: h is Prepared || h is Holding) &&
        (forall (i: Issuer) :: i is Prepared || i is Issued);
    invariant prepared_h: forall (e: ePrepared, h: Holder) :: sent e && e.p == h ==>
        !(h is Start) && !(h is Waiting) &&
        (h is Aborted ==> vtp() is VTPAborted);
    invariant prepared_i: forall (e: ePrepared, i: Issuer) :: sent e && e.p == i ==>
        !(i is Start) && !(i is Waiting) &&
        (i is Aborted ==> vtp() is VTPAborted);
    invariant prepared_set: forall (t: VTP, h: Holder) :: !(t is Start) && h in t.hPrepared ==>
        !(h is Start) && !(h is Waiting) && (h is Aborted ==> t is VTPAborted);
    invariant prepared_iset: forall (t: VTP, i: Issuer) :: !(t is Start) && i in t.iPrepared ==>
        !(i is Start) && !(i is Waiting) && (i is Aborted ==> t is VTPAborted);
}
// VTPConsistent: no holder holds a voucher an issuer aborted, nor the other way round
Theorem VTPConsistent {
    invariant consistent: forall (h: Holder, i: Issuer) :: !(h is Holding && i is Aborted) &&
        !(h is Aborted && i is Issued);
}
// VSpec's view of each voucher is its state; one eValidate, to a phantom voucher
Lemma lifecycle {
    invariant one_validate: forall (e1: eValidate, e2: eValidate) :: sent e1 && sent e2 ==> e1 == e2;
    invariant validate_phantom: forall (e: eValidate, v: Voucher) :: inflight e && e targets v ==>
        v is Start || v is Phantom;
    invariant seen_vouchers: forall (m: machine) :: m in VSpec.vs ==> m is Voucher;
    invariant valid_issued: forall (v: Voucher) :: v is Valid ==> vtp() is VTPIssued;
    invariant phantom: forall (v: Voucher) :: v is Start || v is Phantom ==> !(v in VSpec.vs);
    invariant valid: forall (v: Voucher) :: v is Valid ==> v in VSpec.vs && VSpec.vs[v] == 1 &&
        v.lc == WORKING && !(exists (e: eValidate) :: inflight e && e targets v);
    invariant lc: forall (v: Voucher) :: v is Phantom ==> v.lc == INIT;
}
// VoucherIssue.cfg: INVARIANTS VTPTypeOK VTPConsistent, PROPERTY VSpec (the spec VSpec); three of each, the proof is
// for any number. VTPTypeOK is P's typing and routing.
Proof VoucherIssue_cfg {
    prove setup, routing, decided, VTPConsistent, lifecycle;
}
