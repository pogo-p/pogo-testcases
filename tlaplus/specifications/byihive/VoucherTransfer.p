// VoucherTransfer.tla as P: two-phase commit, the voucher transaction provider (VTP) its manager. TLA's shState,
// dhState and vtpState are the P states of the Source, Dest and VTP machines (source and destination holders), msgs
// the events between them; vtpTPrepared is the VTP's two sets. Spontaneous steps are events a machine sends itself: a
// participant's eChoose (prepare or abort) and the VTP's eTimeout (VTPAbort).
// P differs: a participant takes the decision in Prepared, where upstream's guard (shState[sh] = "holding",
// dhState[dh] = "waiting") leaves it stuck and transferred unreachable (one that hasn't prepared still takes eAbort).
// No step changes vState or vlcState (every voucher stays valid and working), so P has no vouchers, and the "all
// vouchers valid" guards are always true. Any number of sources and dests.

event ePrepared: (p: machine);
event eTransfer;  // the VTP's decision to transfer
event eAbort;
event eTimeout; // the VTP's own: give up
event eChoose;  // a participant's own: prepare or abort
event eOutcome: (p: machine, commit: bool); // a participant's end, told to PTst's specs

pure vtp(): machine;
pure sources(): set[machine];
pure dests(): set[machine];
init-condition vtp() is VTP;
init-condition forall (t1: VTP, t2: VTP) :: t1 == t2;
init-condition forall (m: machine) :: m in sources() == m is Source;
init-condition forall (m: machine) :: m in dests() == m is Dest;
init-condition forall (t: VTP) :: t.sPrepared == default(set[machine]) && t.dPrepared == default(set[machine]);

machine VTP {
    var sPrepared: set[machine];
    var dPrepared: set[machine];

    start state Start {
        entry {
            sPrepared = default(set[machine]);
            dPrepared = default(set[machine]);
            send this, eTimeout;
            goto Init;
        }
    }
    state Init {
        on ePrepared do (m: (p: machine)) { // VTPRcvPrepared, then VTPTransfer once all prepared
            if (m.p in sources()) {
                sPrepared += (m.p);
            } else {
                dPrepared += (m.p);
            }
            if (sPrepared == sources() && dPrepared == dests()) {
                Tell(true);
                goto VTPTransferred;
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
    state VTPTransferred { ignore ePrepared, eTimeout; }
    state VTPAborted { ignore ePrepared; }

    fun Tell(commit: bool) {
        var p: machine;
        foreach (p in sources())
            invariant forall new (e: event) :: (commit && e is eTransfer) || (!commit && e is eAbort);
            invariant forall new (e: eTransfer) :: forall (m: machine) :: e targets m ==> m is Source || m is Dest;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Source || m is Dest;
        {
            if (commit) {
                send p, eTransfer;
            } else {
                send p, eAbort;
            }
        }
        foreach (p in dests())
            invariant forall new (e: event) :: (commit && e is eTransfer) || (!commit && e is eAbort);
            invariant forall new (e: eTransfer) :: forall (m: machine) :: e targets m ==> m is Source || m is Dest;
            invariant forall new (e: eAbort) :: forall (m: machine) :: e targets m ==> m is Source || m is Dest;
        {
            if (commit) {
                send p, eTransfer;
            } else {
                send p, eAbort;
            }
        }
    }
}

machine Source {
    start state Start {
        entry {
            send this, eChoose;
            goto Holding;
        }
    }
    state Holding {
        on eChoose do { // SHPrepare or SHChooseToAbort, or wait
            if ($) {
                send vtp(), ePrepared, (p = this,);
                goto Prepared;
            } else if ($) {
                goto Aborted;
            }
            send this, eChoose;
        }
        on eAbort goto Aborted; // SHRcvAbortMsg
    }
    state Prepared {
        on eTransfer goto Transferred; // SHRcvTransferMsg
        on eAbort goto Aborted;
    }
    state Transferred {
        entry { announce eOutcome, (p = this, commit = true); }
    }
    state Aborted {
        entry { announce eOutcome, (p = this, commit = false); }
        ignore eAbort, eChoose;
    }
}

machine Dest {
    start state Start {
        entry {
            send this, eChoose;
            goto Waiting;
        }
    }
    state Waiting {
        on eChoose do { // DHPrepare or DHChooseToAbort, or wait
            if ($) {
                send vtp(), ePrepared, (p = this,);
                goto Prepared;
            } else if ($) {
                goto Aborted;
            }
            send this, eChoose;
        }
        on eAbort goto Aborted; // DHRcvAbortMsg
    }
    state Prepared {
        on eTransfer goto Holding; // DHRcvTransferMsg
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

Lemma setup {
    invariant vtp_is: vtp() is VTP;
    invariant one_vtp: forall (t1: VTP, t2: VTP) :: t1 == t2;
    invariant sources_are: forall (m: machine) :: m in sources() == m is Source;
    invariant dests_are: forall (m: machine) :: m in dests() == m is Dest;
}
Lemma routing {
    invariant prepared_to: forall (e: ePrepared) :: sent e ==> e targets vtp() && (e.p is Source || e.p is Dest);
    invariant timeout_to: forall (e: eTimeout, m: machine) :: sent e && e targets m ==> m is VTP;
    invariant choose_to: forall (e: eChoose, m: machine) :: sent e && e targets m ==> m is Source || m is Dest;
    invariant transfer_to: forall (e: eTransfer, m: machine) :: sent e && e targets m ==> m is Source || m is Dest;
    invariant abort_to: forall (e: eAbort, m: machine) :: sent e && e targets m ==> m is Source || m is Dest;
    invariant sets: forall (t: VTP, m: machine) :: !(t is Start) ==> (m in t.sPrepared ==> m is Source) &&
        (m in t.dPrepared ==> m is Dest);
}
// The decision: told only once taken, and taken to transfer only when every participant prepared
Lemma decided {
    invariant transfer_transferred: forall (e: eTransfer) :: sent e ==> vtp() is VTPTransferred;
    invariant abort_aborted: forall (e: eAbort) :: sent e ==> vtp() is VTPAborted;
    invariant s_transferred: forall (s: Source) :: s is Transferred ==> vtp() is VTPTransferred;
    invariant d_holding: forall (d: Dest) :: d is Holding ==> vtp() is VTPTransferred;
    invariant all_prepared: vtp() is VTPTransferred ==> (forall (s: Source) :: s is Prepared || s is Transferred) &&
        (forall (d: Dest) :: d is Prepared || d is Holding);
    invariant prepared_s: forall (e: ePrepared, s: Source) :: sent e && e.p == s ==>
        !(s is Start) && !(s is Holding) &&
        (s is Aborted ==> vtp() is VTPAborted);
    invariant prepared_d: forall (e: ePrepared, d: Dest) :: sent e && e.p == d ==>
        !(d is Start) && !(d is Waiting) &&
        (d is Aborted ==> vtp() is VTPAborted);
    invariant prepared_sset: forall (t: VTP, s: Source) :: !(t is Start) && s in t.sPrepared ==>
        !(s is Start) && !(s is Holding) && (s is Aborted ==> t is VTPAborted);
    invariant prepared_dset: forall (t: VTP, d: Dest) :: !(t is Start) && d in t.dPrepared ==>
        !(d is Start) && !(d is Waiting) && (d is Aborted ==> t is VTPAborted);
}
// VTPConsistent: no source gave the voucher away that a dest aborted, nor the other way round
Theorem VTPConsistent {
    invariant consistent: forall (s: Source, d: Dest) :: !(s is Transferred && d is Aborted) &&
        !(s is Aborted && d is Holding);
}
// VoucherTransfer.cfg: INVARIANTS VTPTypeOK VTPConsistent, three of each; the proof is for any number. VTPTypeOK is P's
// typing and routing. Its PROPERTY VSpec is commented out upstream ("Refinement does not hold": vouchers start
// valid, VSpec's phantom).
Proof VoucherTransfer_cfg {
    prove setup, routing, decided, VTPConsistent;
}
