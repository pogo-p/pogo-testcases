-------------------------------- MODULE Poll --------------------------------
(* One round of Slush. Each node asks K other nodes their colour, counts   *)
(* the answers, flips to a colour that K of them have, and is done.        *)
EXTENDS Naturals, FiniteSets

CONSTANTS
  Node,
  K,           \* nodes asked per round
  Atomic,      \* TRUE: all K queries leave in one step, as in Slush.tla; FALSE: one a step, as in Poll.p
  EarlyTally,  \* bug 1: count once all asked SO FAR have answered, not all K
  SilentDone   \* bug 2: a node that is done no longer answers

VARIABLES colour, done, asked, heard, red, blue, msgs
vars == <<colour, done, asked, heard, red, blue, msgs>>

Color == {"Red", "Blue"}
Message == [type : {"query"}, from : Node, to : Node]
           \cup [type : {"reply"}, from : Node, to : Node, colour : Color]
Query(n, m) == [type |-> "query", from |-> n, to |-> m]
Reply(n, m) == [type |-> "reply", from |-> n, to |-> m, colour |-> colour[n]]

Init ==
  /\ colour \in [Node -> Color]
  /\ done = [n \in Node |-> FALSE]
  /\ asked = [n \in Node |-> {}]
  /\ heard = [n \in Node |-> {}]
  /\ red = [n \in Node |-> 0]
  /\ blue = [n \in Node |-> 0]
  /\ msgs = {}

Ask(n) ==
  /\ ~done[n] /\ Cardinality(asked[n]) < K
  /\ \E S \in SUBSET (Node \ ({n} \cup asked[n])) :
       /\ Cardinality(S) = IF Atomic THEN K ELSE 1
       /\ asked' = [asked EXCEPT ![n] = @ \cup S]
       /\ msgs' = msgs \cup {Query(n, m) : m \in S}
  /\ UNCHANGED <<colour, done, heard, red, blue>>

Answer(n) == \E q \in msgs :
  /\ q.type = "query" /\ q.to = n
  /\ msgs' = (msgs \ {q}) \cup (IF SilentDone /\ done[n] THEN {} ELSE {Reply(n, q.from)})
  /\ UNCHANGED <<colour, done, asked, heard, red, blue>>

Hear(n) == \E r \in msgs :
  /\ r.type = "reply" /\ r.to = n
  /\ msgs' = msgs \ {r}
  /\ IF done[n] THEN UNCHANGED <<colour, done, heard, red, blue>>
     ELSE /\ heard' = [heard EXCEPT ![n] = @ \cup {r.from}]
          /\ red' = [red EXCEPT ![n] = @ + IF r.colour = "Red" THEN 1 ELSE 0]
          /\ blue' = [blue EXCEPT ![n] = @ + IF r.colour = "Blue" THEN 1 ELSE 0]
          /\ IF heard'[n] = asked[n] /\ (EarlyTally \/ Cardinality(asked[n]) = K)
             THEN /\ done' = [done EXCEPT ![n] = TRUE]
                  /\ colour' = [colour EXCEPT ![n] =
                       IF red'[n] >= K THEN "Red" ELSE IF blue'[n] >= K THEN "Blue" ELSE @]
             ELSE UNCHANGED <<colour, done>>
  /\ UNCHANGED asked

Next == \E n \in Node : Ask(n) \/ Answer(n) \/ Hear(n)
Spec == Init /\ [][Next]_vars /\ \A n \in Node : WF_vars(Ask(n)) /\ WF_vars(Answer(n)) /\ WF_vars(Hear(n))

(* What Slush's models check: every variable holds the right kind of value *)
TypeInvariant ==
  /\ colour \in [Node -> Color]
  /\ done \in [Node -> BOOLEAN]
  /\ asked \in [Node -> SUBSET Node]
  /\ msgs \subseteq Message

(* What they leave out *)
TallyOK == \A n \in Node : done[n] => red[n] + blue[n] = K
AllFinish == <>(\A n \in Node : done[n])
=============================================================================
