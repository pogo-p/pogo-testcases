------------------------------ MODULE PollQueue ------------------------------
(* Poll.tla, one query a step, with P's messaging: each node takes the      *)
(* messages of its own inbox in the order they came, its reminders to ask   *)
(* again among them. Poll.tla keeps all messages in one set, in no order.   *)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS Node, K,
  Startup, \* TRUE: as in Poll.p, a main machine starts the nodes one a step; a query to one not started waits
  Pause,   \* TRUE: as in P, others may run between a node's two sends, the query and the reminder to itself
  Quiet    \* TRUE: as in pogo, a step that sends nothing goes before those of the nodes after it, which are integers then

VARIABLES colour, done, unasked, asked, red, blue, inbox, waiting, started,
  paused   \* the nodes with a reminder still to send
vars == <<colour, done, unasked, asked, red, blue, inbox, waiting, started, paused>>

Color == {"Red", "Blue"}

Init ==
  /\ colour \in [Node -> Color]
  /\ done = [n \in Node |-> FALSE]
  /\ unasked = [n \in Node |-> Node \ {n}]
  /\ asked = [n \in Node |-> 0]
  /\ red = [n \in Node |-> 0]
  /\ blue = [n \in Node |-> 0]
  /\ inbox = [n \in Node |-> IF Startup THEN <<>> ELSE <<[type |-> "ask"]>>]
  /\ waiting = IF Startup THEN Node ELSE {}  \* main has yet to send them their start
  /\ started = IF Startup THEN {} ELSE Node
  /\ paused = {}

Ask(n) ==
  /\ Head(inbox[n]).type = "ask"
  /\ \E m \in unasked[n] :
       /\ unasked' = [unasked EXCEPT ![n] = @ \ {m}]
       /\ asked' = [asked EXCEPT ![n] = @ + 1]
       /\ inbox' = [inbox EXCEPT
            ![n] = IF asked[n] + 1 < K /\ ~Pause THEN Append(Tail(@), [type |-> "ask"]) ELSE Tail(@),
            ![m] = Append(@, [type |-> "query", from |-> n])]
  /\ paused' = IF asked[n] + 1 < K /\ Pause THEN paused \cup {n} ELSE paused
  /\ UNCHANGED <<colour, done, red, blue>>

Remind(n) ==
  /\ paused' = paused \ {n}
  /\ inbox' = [inbox EXCEPT ![n] = Append(@, [type |-> "ask"])]
  /\ UNCHANGED <<colour, done, unasked, asked, red, blue, waiting, started>>

Answer(n) ==
  /\ Head(inbox[n]).type = "query"
  /\ inbox' = [inbox EXCEPT ![n] = Tail(@),
                            ![Head(inbox[n]).from] = Append(@, [type |-> "reply", colour |-> colour[n]])]
  /\ UNCHANGED <<colour, done, unasked, asked, red, blue, paused>>

(* A node that is done never reads what it asked and counted again, so it forgets that, as pogo does. Only the total stays, for *)
(* TallyOK. *)
Hear(n) ==
  /\ Head(inbox[n]).type = "reply"
  /\ inbox' = [inbox EXCEPT ![n] = Tail(@)]
  /\ LET r == red[n] + IF Head(inbox[n]).colour = "Red" THEN 1 ELSE 0
         b == blue[n] + IF Head(inbox[n]).colour = "Blue" THEN 1 ELSE 0
     IN IF r + b = K
        THEN /\ done' = [done EXCEPT ![n] = TRUE]
             /\ colour' = [colour EXCEPT ![n] = IF r >= K THEN "Red" ELSE IF b >= K THEN "Blue" ELSE @]
             /\ red' = [red EXCEPT ![n] = r + b]
             /\ blue' = [blue EXCEPT ![n] = 0]
             /\ asked' = [asked EXCEPT ![n] = 0]
             /\ unasked' = [unasked EXCEPT ![n] = {}]
        ELSE /\ red' = [red EXCEPT ![n] = r]
             /\ blue' = [blue EXCEPT ![n] = b]
             /\ UNCHANGED <<colour, done, unasked, asked>>
  /\ UNCHANGED paused

(* Main goes through the nodes in one fixed order *)
SendStart ==
  /\ waiting # {}
  /\ LET n == CHOOSE m \in waiting : TRUE IN
       /\ waiting' = waiting \ {n}
       /\ inbox' = [inbox EXCEPT ![n] = Append(@, [type |-> "start"])]
  /\ UNCHANGED <<colour, done, unasked, asked, red, blue, started, paused>>

NotStart(m) == m.type # "start"
Start(n) ==
  /\ n \notin started
  /\ \E i \in DOMAIN inbox[n] : inbox[n][i].type = "start"
  /\ started' = started \cup {n}
  /\ inbox' = [inbox EXCEPT ![n] = Append(SelectSeq(@, NotStart), [type |-> "ask"])]
  /\ UNCHANGED <<colour, done, unasked, asked, red, blue, waiting, paused>>

SendsNothing(n) ==
  n \in started \ paused /\ inbox[n] # <<>> /\ Head(inbox[n]).type = "reply" /\ red[n] + blue[n] + 1 < K
Tried(n) == IF Quiet THEN \A m \in Node : m < n => ~SendsNothing(m) ELSE TRUE

Next ==
  \/ SendStart
  \/ \E n \in Node : Tried(n) /\ Start(n)
  \/ \E n \in paused : Remind(n)
  \/ \E n \in started \ paused :
       Tried(n) /\ inbox[n] # <<>> /\ (Ask(n) \/ Answer(n) \/ Hear(n)) /\ UNCHANGED <<waiting, started>>
Spec == Init /\ [][Next]_vars

TallyOK == \A n \in Node : done[n] => red[n] + blue[n] = K
=============================================================================
