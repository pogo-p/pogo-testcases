-------------------------------- MODULE Ring --------------------------------
(* Ring.p, step for step: leader election in a ring (Chang and Roberts).    *)
(* README.md says what "step for step" takes.                               *)
EXTENDS Integers, Sequences

CONSTANTS N

VARIABLES inbox,
  started,  \* the nodes that know their next; the others leave their messages for later
  starting  \* the node that the main machine tells next
vars == <<inbox, started, starting>>

Node == 1 .. N
Number(n) == N + 1 - n
After(n) == IF n < N THEN n + 1 ELSE 1

Init ==
  /\ inbox = [n \in Node |-> <<>>]
  /\ started = [n \in Node |-> FALSE]
  /\ starting = 1

SendNext ==
  /\ starting <= N
  /\ inbox' = [inbox EXCEPT ![starting] = Append(@, [type |-> "next"])]
  /\ starting' = starting + 1
  /\ UNCHANGED started

NotNext(m) == m.type # "next"
Start(n) ==
  /\ ~started[n] /\ n < starting
  /\ started' = [started EXCEPT ![n] = TRUE]
  /\ inbox' = [inbox EXCEPT ![n] = SelectSeq(@, NotNext), ![After(n)] = Append(@, [type |-> "number", number |-> Number(n)])]
  /\ UNCHANGED starting

(* The message at the head of n's inbox stops here *)
Stops(n) == LET m == Head(inbox[n]) IN IF m.type = "number" THEN m.number < Number(n) ELSE m.number = Number(n)

Pass(n) ==
  /\ started[n] /\ inbox[n] # <<>>
  /\ LET m == Head(inbox[n]) IN
       inbox' = IF Stops(n) THEN [inbox EXCEPT ![n] = Tail(@)]
                ELSE [inbox EXCEPT ![n] = Tail(@), ![After(n)] = Append(@, IF m.number = Number(n) THEN [m EXCEPT !.type = "leader"] ELSE m)]
  /\ UNCHANGED <<started, starting>>

Quiet(n) == started[n] /\ inbox[n] # <<>> /\ Stops(n)

Next ==
  \/ SendNext
  \/ \E n \in Node : (\A k \in 1 .. n - 1 : ~Quiet(k)) /\ (Start(n) \/ Pass(n))
Spec == Init /\ [][Next]_vars

(* Only the largest number leads *)
Safe == \A n \in Node : \A i \in DOMAIN inbox[n] : inbox[n][i].type = "leader" => inbox[n][i].number = N
=============================================================================
