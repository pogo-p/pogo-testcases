// VoucherRedeem.tla as P: two-phase commit, the voucher transaction provider (VTP) its manager. TLA's hState,
// cState and vtpState are the P states of the Holder, Collector and VTP machines, vState and vlcState a Voucher's
// state and lc, msgs the events between them; vtpRPrepared is the VTP's two sets. Spontaneous steps are events a
// machine sends itself: a participant's eChoose (prepare or abort) and the VTP's eTimeout (VTPAbort).
// P differs: a participant takes the decision in Prepared, where upstream's guard (hState[h] = "holding", cState[c] =
// "waiting") leaves it stuck and redeemed unreachable (one that hasn't prepared still takes eAbort); the "all
// vouchers valid" guards are what a participant can't see and are dropped (no one redeems after the VTP is done).
// VTPRedeem's voucher is told eRedeemV. Any number of holders, collectors and vouchers.


enum LC { INIT, WORKING, DONE }

event ePrepared: (p: machine);
event eRedeem;  // the VTP's decision to redeem
event eAbort;
event eRedeemV; // vState[v]' = "redeemed"
event eTimeout; // the VTP's own: give up
event eChoose;  // a participant's own: prepare or abort
event eOutcome: (p: machine, commit: bool); // a participant's end, told to PTst's specs

pure vtp(): machine;
pure holders(): set[machine];
pure collectors(): set[machine];
pure vouchers(): set[machine];
init-condition vtp() is VTP;
init-condition forall (t1: VTP, t2: VTP) :: t1 == t2;
init-condition forall (m: machine) :: m in holders() == m is Holder;
init-condition forall (m: machine) :: m in collectors() == m is Collector;
init-condition forall (m: machine) :: m in vouchers() == m is Voucher;
init-condition exists (v: Voucher) :: v in vouchers();
init-condition forall (t: VTP) :: t.hPrepared == default(set[machine]) && t.cPrepared == default(set[machine]);
init-condition forall (v: Voucher) :: v.lc == INIT;

machine VTP {
    var hPrepared: set[machine];
    var cPrepared: set[machine];

    start state Start {
        entry {
            hPrepared = default(set[machine]);
            cPrepared = default(set[machine]);
            send this, eTimeout;
            goto Init;
        }
    }
    state Init {
        on ePrepared do (m: (p: machine)) { // VTPRcvPrepared, then VTPRedeem once all prepared
            var v: machine;
            if (m.p in holders()) {
                hPrepared += (m.p);
            } else {
                cPrepared += (m.p);
            }
            if (hPrepared == holders() && cPrepared == collectors()) {
                v = choose(vouchers());
                Tell(true);
                send v, eRedeemV;
                goto VTPRedeemed;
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
    state VTPRedeemed { ignore ePrepared, eTimeout; }
    state VTPAborted { ignore ePrepared; }

    fun Tell(commit: bool) {
        var p: machine;
        foreach (p in holders())
            invariant forall new (e: event) :: (commit && e is eRedeem) || (!commit && e is eAbort);
            invariant forall new (e: eRedeem) :: forall (m: machine) :: e targets m ==> m is Holder || m is Collector;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Collector;
        {
            if (commit) {
                send p, eRedeem;
            } else {
                send p, eAbort;
            }
        }
        foreach (p in collectors())
            invariant forall new (e: event) :: (commit && e is eRedeem) || (!commit && e is eAbort);
            invariant forall new (e: eRedeem) :: forall (m: machine) :: e targets m ==> m is Holder || m is Collector;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Holder || m is Collector;
        {
            if (commit) {
                send p, eRedeem;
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
        on eRedeem goto Redeemed; // HRcvRedeemMsg
        on eAbort goto Aborted;
    }
    state Redeemed {
        entry { announce eOutcome, (p = this, commit = true); }
    }
    state Aborted {
        entry { announce eOutcome, (p = this, commit = false); }
        ignore eAbort, eChoose;
    }
}

machine Collector {
    start state Start {
        entry {
            send this, eChoose;
            goto Waiting;
        }
    }
    state Waiting {
        on eChoose do { // CPrepare or CChooseToAbort, or wait
            if ($) {
                send vtp(), ePrepared, (p = this,);
                goto Prepared;
            } else if ($) {
                goto Aborted;
            }
            send this, eChoose;
        }
        on eAbort goto Aborted; // CRcvAbortMsg
    }
    state Prepared {
        on eRedeem goto Redeemed; // CRcvRedeemMsg
        on eAbort goto Aborted;
    }
    state Redeemed {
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
        on eRedeemV do {
            lc = DONE;
            goto Redeemed;
        }
    }
    state Redeemed { }
}

Lemma setup {
    invariant vtp_is: vtp() is VTP;
    invariant one_vtp: forall (t1: VTP, t2: VTP) :: t1 == t2;
    invariant holders_are: forall (m: machine) :: m in holders() == m is Holder;
    invariant collectors_are: forall (m: machine) :: m in collectors() == m is Collector;
    invariant vouchers_are: forall (m: machine) :: m in vouchers() == m is Voucher;
    invariant some_voucher: exists (v: Voucher) :: v in vouchers();
}
Lemma routing {
    invariant prepared_to: forall (e: ePrepared) :: sent e ==> e targets vtp() && (e.p is Holder || e.p is Collector);
    invariant timeout_to: forall (e: eTimeout, m: machine) :: sent e && e targets m ==> m is VTP;
    invariant choose_to: forall (e: eChoose, m: machine) :: sent e && e targets m ==> m is Holder || m is Collector;
    invariant redeem_to: forall (e: eRedeem, m: machine) :: sent e && e targets m ==> m is Holder || m is Collector;
    invariant abort_to: forall (e: eAbort, m: machine) :: sent e && e targets m ==> m is Holder || m is Collector;
    invariant redeemv_to: forall (e: eRedeemV, m: machine) :: sent e && e targets m ==> m is Voucher;
    invariant sets: forall (t: VTP, m: machine) :: !(t is Start) ==> (m in t.hPrepared ==> m is Holder) &&
        (m in t.cPrepared ==> m is Collector);
}
// The decision: told only once taken, and taken to redeem only when every participant prepared
Lemma decided {
    invariant redeem_redeemed: forall (e: eRedeem) :: sent e ==> vtp() is VTPRedeemed;
    invariant abort_aborted: forall (e: eAbort) :: sent e ==> vtp() is VTPAborted;
    invariant redeemv_redeemed: forall (e: eRedeemV) :: sent e ==> vtp() is VTPRedeemed;
    invariant h_redeemed: forall (h: Holder) :: h is Redeemed ==> vtp() is VTPRedeemed;
    invariant c_redeemed: forall (c: Collector) :: c is Redeemed ==> vtp() is VTPRedeemed;
    invariant all_prepared: vtp() is VTPRedeemed ==> (forall (h: Holder) :: h is Prepared || h is Redeemed) &&
        (forall (c: Collector) :: c is Prepared || c is Redeemed);
    invariant prepared_h: forall (e: ePrepared, h: Holder) :: sent e && e.p == h ==>
        !(h is Start) && !(h is Holding) &&
        (h is Aborted ==> vtp() is VTPAborted);
    invariant prepared_c: forall (e: ePrepared, c: Collector) :: sent e && e.p == c ==>
        !(c is Start) && !(c is Waiting) &&
        (c is Aborted ==> vtp() is VTPAborted);
    invariant prepared_set: forall (t: VTP, h: Holder) :: !(t is Start) && h in t.hPrepared ==>
        !(h is Start) && !(h is Holding) && (h is Aborted ==> t is VTPAborted);
    invariant prepared_cset: forall (t: VTP, c: Collector) :: !(t is Start) && c in t.cPrepared ==>
        !(c is Start) && !(c is Waiting) && (c is Aborted ==> t is VTPAborted);
}
// VTPConsistent: no holder redeemed a voucher a collector aborted, nor the other way round
Theorem VTPConsistent {
    invariant consistent: forall (h: Holder, c: Collector) :: !(h is Redeemed && c is Aborted) &&
        !(h is Aborted && c is Redeemed);
}
// One eRedeemV, to a valid voucher; a voucher's life cycle matches its state
Lemma lifecycle {
    invariant one_redeemv: forall (e1: eRedeemV, e2: eRedeemV) :: sent e1 && sent e2 ==> e1 == e2;
    invariant redeemv_valid: forall (e: eRedeemV, v: Voucher) :: inflight e && e targets v ==>
        v is Start || v is Valid;
    invariant redeemed: forall (v: Voucher) :: v is Redeemed ==> vtp() is VTPRedeemed && v.lc == DONE &&
        !(exists (e: eRedeemV) :: inflight e && e targets v);
    invariant valid: forall (v: Voucher) :: v is Valid ==> v.lc == WORKING;
}
// VoucherRedeem.cfg: INVARIANTS VTPTypeOK VTPConsistent, three of each; the proof is for any number. VTPTypeOK is P's
// typing and routing. Its PROPERTY VSpec is commented out upstream ("Refinement does not hold": vouchers start
// valid, VSpec's phantom).
Proof VoucherRedeem_cfg {
    prove setup, routing, decided, VTPConsistent, lifecycle;
}
