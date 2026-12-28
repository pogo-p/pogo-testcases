-------------------------------- MODULE Lock --------------------------------
(* Lock.p, step for step: a lock that numbers its grants, and a store that  *)
(* takes no write with an older number than its last. README.md says what   *)
(* "step for step" takes.                                                   *)
EXTENDS Integers, Sequences

CONSTANTS N, Rounds

VARIABLES waiting, held, number, last, round, inbox,
  starting, \* the clients that the main machine has yet to start
  todo      \* what a client still has to send in this step
vars == <<waiting, held, number, last, round, inbox, starting, todo>>

Client == 1 .. N
Server == N + 1
Store == N + 2
Msg(m) == Head(inbox[m])

Init ==
  /\ waiting = <<>> /\ held = FALSE /\ number = 0 /\ last = 0
  /\ round = [c \in Client |-> 0]
  /\ inbox = [m \in 1 .. N + 2 |-> <<>>]
  /\ starting = 1
  /\ todo = [c \in Client |-> <<>>]

SendStart ==
  /\ starting <= N
  /\ inbox' = [inbox EXCEPT ![starting] = Append(@, [type |-> "start"])]
  /\ starting' = starting + 1
  /\ UNCHANGED <<waiting, held, number, last, round, todo>>

Start(c) ==
  /\ inbox[c] # <<>> /\ Msg(c).type = "start"
  /\ inbox' = [inbox EXCEPT ![c] = Tail(@), ![Server] = Append(@, [type |-> "lock", from |-> c])]
  /\ UNCHANGED <<waiting, held, number, last, round, starting, todo>>

(* A client writes, unlocks and may ask again: three sends *)
Work(c) ==
  /\ inbox[c] # <<>> /\ Msg(c).type = "grant"
  /\ inbox' = [inbox EXCEPT ![c] = Tail(@), ![Store] = Append(@, Msg(c).number)]
  /\ round' = [round EXCEPT ![c] = @ + 1]
  /\ todo' = [todo EXCEPT ![c] = IF round[c] + 1 < Rounds
                                 THEN <<[type |-> "unlock"], [type |-> "lock", from |-> c]>>
                                 ELSE <<[type |-> "unlock"]>>]
  /\ UNCHANGED <<waiting, held, number, last, starting>>

Send(c) ==
  /\ todo[c] # <<>>
  /\ inbox' = [inbox EXCEPT ![Server] = Append(@, Head(todo[c]))]
  /\ todo' = [todo EXCEPT ![c] = Tail(@)]
  /\ UNCHANGED <<waiting, held, number, last, round, starting>>

Grant(c) ==
  /\ number' = number + 1
  /\ inbox' = [inbox EXCEPT ![Server] = Tail(@), ![c] = Append(@, [type |-> "grant", number |-> number + 1])]

Serve ==
  /\ inbox[Server] # <<>>
  /\ IF Msg(Server).type = "lock"
     THEN IF held
          THEN /\ waiting' = Append(waiting, Msg(Server).from)
               /\ inbox' = [inbox EXCEPT ![Server] = Tail(@)]
               /\ UNCHANGED <<held, number>>
          ELSE held' = TRUE /\ Grant(Msg(Server).from) /\ UNCHANGED waiting
     ELSE IF waiting = <<>>
          THEN /\ held' = FALSE
               /\ inbox' = [inbox EXCEPT ![Server] = Tail(@)]
               /\ UNCHANGED <<waiting, number>>
          ELSE waiting' = Tail(waiting) /\ Grant(Head(waiting)) /\ UNCHANGED held
  /\ UNCHANGED <<last, round, starting, todo>>

Write ==
  /\ last' = Msg(Store)
  /\ inbox' = [inbox EXCEPT ![Store] = Tail(@)]
  /\ UNCHANGED <<waiting, held, number, round, starting, todo>>

(* The server sends nothing in this step, so the clients can wait for it *)
Quiet == inbox[Server] # <<>> /\ IF Msg(Server).type = "lock" THEN held ELSE waiting = <<>>

Next ==
  IF inbox[Store] # <<>> THEN Write
  ELSE \/ SendStart
       \/ Serve
       \/ \E c \in Client : IF todo[c] # <<>> THEN Send(c) ELSE ~Quiet /\ (Start(c) \/ Work(c))
Spec == Init /\ [][Next]_vars

(* The store is sent no old write *)
Safe == inbox[Store] # <<>> => Msg(Store) > last
=============================================================================
