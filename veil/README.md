# Veil's examples

`Examples/` has the five examples of [Veil](https://github.com/verse-lab/veil) whose protocols pogo proves too, copied at commit
`d618dab314bf67d96f78e1ef226e9b2eb45f9080` under its Apache licence (`LICENSE`). Never edited.

`corrected/` is ours: an example that doesn't prove what it says, with the correction. The top of the file says what was wrong.

| Protocol | Veil | P |
|---|---|---|
| Leader election in a ring | [Ring](Examples/Ivy/Ring.lean) | [3_RingLeaderVerification](https://github.com/pogo-p/pogo/tree/main/testdata/pogo/verify/3_RingLeaderVerification) |
| Two-phase commit | [TwoPhaseCommit](Examples/Ivy/TwoPhaseCommit.lean) | [2_TwoPhaseCommitVerification/Single](../p/Tutorial/Advanced/2_TwoPhaseCommitVerification/Single) |
| A lock passed between nodes | [DecentralizedLock](Examples/Ivy/DecentralizedLock.lean), [corrected](corrected/DecentralizedLock.lean) | [6_DistributedLock](https://github.com/pogo-p/pogo/tree/main/testdata/pogo/verify/6_DistributedLock) |
| Paxos | [PaxosEPR](Examples/Ivy/PaxosEPR.lean) | [4_Paxos](https://github.com/pogo-p/pogo/tree/main/testdata/pogo/verify/4_Paxos) |
| Peterson's mutual exclusion | [Peterson](Examples/TLA/Peterson.lean) | [Peterson](../tlaplus/specifications/locks_auxiliary_vars/Peterson.p) |

They aren't cases of the runner: `mise run bench-veil` in pogo's repository times both tools on them ([the script](../bench/veil/run.sh)). What it finds is in
[pogo or Veil?](https://github.com/pogo-p/pogo/blob/main/docs/pogo-or-veil.md#speed)
