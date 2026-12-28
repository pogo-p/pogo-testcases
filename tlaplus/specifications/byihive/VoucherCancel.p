// VoucherCancel.tla as P: two-phase commit, the voucher transaction provider (VTP) its manager. TLA's hState, iState
// and vtpState are the P states of the Holder, Issuer and VTP machines, vState and vlcState a Voucher's state and lc,
// msgs the events between them; vtpCPrepared is the VTP's two sets. Spontaneous steps are events a machine sends
// itself: a participant's eChoose (prepare or abort) and the VTP's eTimeout (VTPAbort).
// P differs: a participant takes the decision in Prepared, where upstream's guard (hState[h] = "holding", iState[i] =
// "waiting") leaves it stuck and cancelled unreachable (one that hasn't prepared still takes eAbort); the "all
// vouchers valid" guards are what a participant can't see and are dropped (no one cancels after the VTP is done).
// VTPCancel's voucher is told eCancelV. Any number of holders, issuers and vouchers.


enum LC { INIT, WORKING, DONE }

event ePrepared: (p: machine);
event eCancel;  // the VTP's decision to cancel
event eAbort;
event eCancelV; // vState[v]' = "cancelled"
event eTimeout; // the VTP's own: give up
event eChoose;  // a participant's own: prepare or abort
event eOutcome: (p: machine, commit: bool); // a participant's end, told to PTst's specs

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
        on ePrepared do (m: (p: machine)) { // VTPRcvPrepared, then VTPCancel once all prepared
            var v: machine;
            if (m.p in holders()) {
                hPrepared += (m.p);
            } else {
                iPrepared += (m.p);
            }
            if (hPrepared == holders() && iPrepared == issuers()) {
                v = choose(vouchers());
                Tell(true);
                send v, eCancelV;
                goto VTPCancelled;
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
    state VTPCancelled { ignore ePrepared, eTimeout; }
    state VTPAborted { ignore ePrepared; }

    fun Tell(commit: bool) {
        var p: machine;
        foreach (p in holders())
            invariant forall new (e: event) :: (commit && e is eCancel) || (!commit && e is eAbort);
            invariant forall new (e: eCancel) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
        {
            if (commit) {
                send p, eCancel;
            } else {
                send p, eAbort;
            }
        }
        foreach (p in issuers())
            invariant forall new (e: event) :: (commit && e is eCancel) || (!commit && e is eAbort);
            invariant forall new (e: eCancel) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Issuer;
        {
            if (commit) {
                send p, eCancel;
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
            goto Holding;
        }
    }
    state Holding {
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
        on eCancel goto Cancelled; // HRcvCancelMsg
        on eAbort goto Aborted;
    }
    state Cancelled {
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
        on eCancel goto Cancelled; // IRcvCancelMsg
        on eAbort goto Aborted;
    }
    state Cancelled {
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
            lc = WORKING;
            goto Valid;
        }
    }
    state Valid {
        on eCancelV do {
            lc = DONE;
            goto Cancelled;
        }
    }
    state Cancelled { }
}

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
    invariant cancel_to: forall (e: eCancel, m: machine) :: sent e && e targets m ==> m is Holder || m is Issuer;
    invariant abort_to: forall (e: eAbort, m: machine) :: sent e && e targets m ==> m is Holder || m is Issuer;
    invariant cancelv_to: forall (e: eCancelV, m: machine) :: sent e && e targets m ==> m is Voucher;
    invariant sets: forall (t: VTP, m: machine) :: !(t is Start) ==> (m in t.hPrepared ==> m is Holder) &&
        (m in t.iPrepared ==> m is Issuer);
}
// The decision: told only once taken, and taken to cancel only when every participant prepared
Lemma decided {
    invariant cancel_cancelled: forall (e: eCancel) :: sent e ==> vtp() is VTPCancelled;
    invariant abort_aborted: forall (e: eAbort) :: sent e ==> vtp() is VTPAborted;
    invariant cancelv_cancelled: forall (e: eCancelV) :: sent e ==> vtp() is VTPCancelled;
    invariant h_cancelled: forall (h: Holder) :: h is Cancelled ==> vtp() is VTPCancelled;
    invariant i_cancelled: forall (i: Issuer) :: i is Cancelled ==> vtp() is VTPCancelled;
    invariant all_prepared: vtp() is VTPCancelled ==> (forall (h: Holder) :: h is Prepared || h is Cancelled) &&
        (forall (i: Issuer) :: i is Prepared || i is Cancelled);
    invariant prepared_h: forall (e: ePrepared, h: Holder) :: sent e && e.p == h ==>
        !(h is Start) && !(h is Holding) &&
        (h is Aborted ==> vtp() is VTPAborted);
    invariant prepared_i: forall (e: ePrepared, i: Issuer) :: sent e && e.p == i ==>
        !(i is Start) && !(i is Waiting) &&
        (i is Aborted ==> vtp() is VTPAborted);
    invariant prepared_set: forall (t: VTP, h: Holder) :: !(t is Start) && h in t.hPrepared ==>
        !(h is Start) && !(h is Holding) && (h is Aborted ==> t is VTPAborted);
    invariant prepared_iset: forall (t: VTP, i: Issuer) :: !(t is Start) && i in t.iPrepared ==>
        !(i is Start) && !(i is Waiting) && (i is Aborted ==> t is VTPAborted);
}
// VTPConsistent: no holder cancelled a voucher an issuer aborted, nor the other way round
Theorem VTPConsistent {
    invariant consistent: forall (h: Holder, i: Issuer) :: !(h is Cancelled && i is Aborted) &&
        !(h is Aborted && i is Cancelled);
}
// One eCancelV, to a valid voucher; a voucher's life cycle matches its state
Lemma lifecycle {
    invariant one_cancelv: forall (e1: eCancelV, e2: eCancelV) :: sent e1 && sent e2 ==> e1 == e2;
    invariant cancelv_valid: forall (e: eCancelV, v: Voucher) :: inflight e && e targets v ==>
        v is Start || v is Valid;
    invariant cancelled: forall (v: Voucher) :: v is Cancelled ==> vtp() is VTPCancelled && v.lc == DONE &&
        !(exists (e: eCancelV) :: inflight e && e targets v);
    invariant valid: forall (v: Voucher) :: v is Valid ==> v.lc == WORKING;
}
// VoucherCancel.cfg: INVARIANTS VTPTypeOK VTPConsistent, three of each; the proof is for any number. VTPTypeOK is P's
// typing and routing. Its PROPERTY VSpec is commented out upstream ("Refinement seems not to hold": vouchers start
// valid, VSpec's phantom).
Proof VoucherCancel_cfg {
    prove setup, routing, decided, VTPConsistent, lifecycle;
}
