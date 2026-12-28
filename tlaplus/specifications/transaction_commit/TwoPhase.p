// TwoPhase.tla as P: two-phase commit with a transaction manager. TLA's rmState and tmState are the P states of the RM
// and TM machines, its set of messages ever sent the events between them. The spontaneous steps are events a machine
// sends itself: an RM's eChoose, to prepare or give up, and the TM's eTimeout (TMAbort). Any number of RMs.

event ePrepared: (rm: RM);
event eCommit;
event eAbort;
event eTimeout; // the TM's own: it waited long enough
event eChoose;  // an RM's own: prepare or abort

pure tm(): machine;
pure rms(): set[machine];

machine TM {
    var prepared: set[machine];

    start state Init {
        entry { send this, eTimeout; }
        // TMRcvPrepared, then TMCommit once every RM prepared
        on ePrepared do (p: (rm: RM)) {
            var r: machine;
            prepared += (p.rm);
            if (prepared == rms()) {
                foreach (r in rms())
                    invariant forall new (e: event) :: e is eCommit;
                    invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in rms();
                {
                    send r, eCommit;
                }
                goto TMCommitted;
            }
        }
        on eTimeout do { // TMAbort
            var r: machine;
            foreach (r in rms())
                invariant forall new (e: event) :: e is eAbort;
                invariant forall new (e: event) :: forall (m: machine) :: e targets m ==> m in rms();
            {
                send r, eAbort;
            }
            goto TMAborted;
        }
    }
    state TMCommitted { ignore ePrepared, eTimeout; }
    state TMAborted { ignore ePrepared, eTimeout; }
}

machine RM {
    start state Working {
        entry { send this, eChoose; }
        on eChoose do { // RMPrepare or RMChooseToAbort
            if ($) {
                send tm(), ePrepared, (rm = this,);
                goto Prepared;
            }
            goto Aborted;
        }
        on eAbort goto Aborted;
    }
    state Prepared {
        on eCommit goto Committed; // RMRcvCommitMsg
        on eAbort goto Aborted;    // RMRcvAbortMsg
    }
    state Committed { }
    state Aborted { ignore eAbort, eChoose; }
}

init-condition tm() is TM;
init-condition forall (t1: TM, t2: TM) :: t1 == t2;
init-condition forall (m: machine) :: m in rms() == m is RM;
init-condition forall (t: TM) :: t.prepared == default(set[machine]);

// TwoPhase.cfg: INVARIANT TPTypeOK. P types the states and sets; what is left is where machines and messages go.
Theorem TPTypeOK {
    invariant tm_is_tm: tm() is TM;
    invariant one_tm: forall (t1: TM, t2: TM) :: t1 == t2;
    invariant rm_set: forall (m: machine) :: m in rms() == m is RM;
    invariant prepared_rms: forall (t: TM, r: machine) :: r in t.prepared ==> r is RM;
    invariant prepared_msg_rm: forall (e: ePrepared) :: sent e ==> e.rm is RM;
    invariant prepared_to_tm: forall (e: ePrepared) :: sent e ==> e targets tm();
    invariant timeout_to_tm: forall (e: eTimeout, m: machine) :: sent e && e targets m ==> m is TM;
    invariant choose_to_rm: forall (e: eChoose, m: machine) :: sent e && e targets m ==> m is RM;
    invariant commit_to_rms: forall (e: eCommit, m: machine) :: sent e && e targets m ==> m in rms();
    invariant abort_to_rms: forall (e: eAbort, m: machine) :: sent e && e targets m ==> m in rms();
}
Proof TwoPhase_cfg {
    prove TPTypeOK;
}

// TwoPhase_proof.tla: THEOREM TypeCorrect (TPTypeOK), LEMMA InvInductive (Inv) and THEOREM Consistency
// (TC!TCConsistent, the property TwoPhase refines).
Theorem Inv {
    invariant commit_means_committed: forall (e: eCommit) :: sent e ==> tm() is TMCommitted;
    invariant abort_means_aborted: forall (e: eAbort) :: sent e ==> tm() is TMAborted;
    invariant rm_committed: forall (r: RM) :: r is Committed ==> tm() is TMCommitted;
    invariant tm_committed: tm() is TMCommitted ==> forall (r: RM) :: r is Prepared || r is Committed;
    invariant prepared_msg: forall (e: ePrepared) :: sent e ==> !(e.rm is Working) && (e.rm is Aborted ==> tm() is TMAborted);
    invariant prepared_set: forall (t: TM, r: machine) :: r in t.prepared ==>
        !(r is Working) && (r is Aborted ==> t is TMAborted);
}
Theorem TCConsistent {
    invariant consistent: forall (r1: RM, r2: RM) :: !(r1 is Aborted && r2 is Committed);
}
Proof TwoPhase_proof {
    prove TPTypeOK;
    prove Inv using TPTypeOK;
    prove TCConsistent using TPTypeOK, Inv;
}
