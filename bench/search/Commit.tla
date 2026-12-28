------------------------------- MODULE Commit -------------------------------
(* Commit.p, step for step: two-phase commit, Rounds transactions one after *)
(* another. README.md says what "step for step" takes.                      *)
EXTENDS Integers, Sequences

CONSTANTS N, Rounds

VARIABLES voted, votes, yes, round, inbox,
  todo   \* what the coordinator still has to send in this step
vars == <<voted, votes, yes, round, inbox, todo>>

P == 1 .. N
C == N + 1
Msg(m) == Head(inbox[m])
Has(m, type) == inbox[m] # <<>> /\ Msg(m).type = type
Prepare == [p \in P |-> [to |-> p, msg |-> [type |-> "prepare"]]]
Decide(y) == [p \in P |-> [to |-> p, msg |-> [type |-> "decide", commit |-> y]]]

Init ==
  /\ voted = [p \in P |-> FALSE]
  /\ votes = 0 /\ yes = TRUE /\ round = 0
  /\ inbox = [m \in 1 .. C |-> <<>>]
  /\ todo = Prepare

Send ==
  /\ todo # <<>>
  /\ inbox' = [inbox EXCEPT ![Head(todo).to] = Append(@, Head(todo).msg)]
  /\ todo' = Tail(todo)
  /\ UNCHANGED <<voted, votes, yes, round>>

Vote(p) ==
  /\ Has(p, "prepare")
  /\ \E v \in BOOLEAN :
       /\ voted' = [voted EXCEPT ![p] = v]
       /\ inbox' = [inbox EXCEPT ![p] = Tail(@), ![C] = Append(@, [type |-> "vote", yes |-> v])]
  /\ UNCHANGED <<votes, yes, round, todo>>

Learn(p) ==
  /\ voted' = [voted EXCEPT ![p] = FALSE]
  /\ inbox' = [inbox EXCEPT ![p] = Tail(@)]
  /\ UNCHANGED <<votes, yes, round, todo>>

Count ==
  /\ todo = <<>> /\ inbox[C] # <<>>
  /\ LET y == yes /\ Msg(C).yes
         more == round + 1 < Rounds
         sends == IF more THEN Decide(y) \o Prepare ELSE Decide(y)
     IN IF votes + 1 < N
        THEN /\ votes' = votes + 1 /\ yes' = y
             /\ inbox' = [inbox EXCEPT ![C] = Tail(@)]
             /\ UNCHANGED <<round, todo>>
        ELSE /\ round' = round + 1
             /\ votes' = IF more THEN 0 ELSE N
             /\ yes' = IF more THEN TRUE ELSE y
             /\ inbox' = [inbox EXCEPT ![C] = Tail(@), ![1] = Append(@, Head(sends).msg)]
             /\ todo' = Tail(sends)
  /\ UNCHANGED voted

Learns(p) == Has(p, "decide")
Next ==
  IF \E p \in P : Learns(p)
  THEN Learn(CHOOSE p \in P : Learns(p) /\ \A q \in P : q < p => ~Learns(q))
  ELSE Send \/ Count \/ \E p \in P : Vote(p)
Spec == Init /\ [][Next]_vars

(* No participant that voted no is told to commit *)
Safe == \A p \in P : Has(p, "decide") => (Msg(p).commit => voted[p])
=============================================================================
