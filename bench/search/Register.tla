------------------------------ MODULE Register ------------------------------
(* Register.p, step for step: a register kept by replicas (Attiya, Bar-Noy  *)
(* and Dolev), with a writer and a reader. README.md says what "step for    *)
(* step" takes.                                                             *)
EXTENDS Integers, Sequences

CONSTANTS N, Writes, Reads

VARIABLES
  value,              \* of each replica
  wid, wacks,         \* the writer: the write under way, 0 before the first
  at, id, acks, best, last, \* the reader
  inbox,
  todo                \* what the writer and the reader still have to send in this step
vars == <<value, wid, wacks, at, id, acks, best, last, inbox, todo>>
reader == <<at, id, acks, best, last>>

Replica == 1 .. N
Writer == N + 1
Reader == N + 2
Msg(m) == Head(inbox[m])
Max(a, b) == IF a > b THEN a ELSE b
Store(m, i, v) == [r \in Replica |-> [type |-> "store", from |-> m, id |-> i, value |-> v]]
Load(i) == [r \in Replica |-> [type |-> "load", from |-> Reader, id |-> i]]

Init ==
  /\ value = [r \in Replica |-> 0]
  /\ wid = 0 /\ wacks = 0
  /\ at = "none" /\ id = 0 /\ acks = 0 /\ best = 0 /\ last = 0
  /\ inbox = [m \in 1 .. N + 2 |-> <<>>]
  /\ todo = [m \in {Writer, Reader} |-> <<>>]

(* m, done with the first message of its inbox if took, starts to send msgs, the i-th to replica i *)
Begin(m, took, msgs) ==
  /\ inbox' = [inbox EXCEPT ![m] = IF took THEN Tail(@) ELSE @, ![1] = Append(@, msgs[1])]
  /\ todo' = [todo EXCEPT ![m] = Tail(msgs)]

Send(m) ==
  /\ todo[m] # <<>>
  /\ LET r == N + 1 - Len(todo[m]) IN inbox' = [inbox EXCEPT ![r] = Append(@, Head(todo[m]))]
  /\ todo' = [todo EXCEPT ![m] = Tail(@)]
  /\ UNCHANGED <<value, wid, wacks, at, id, acks, best, last>>

Serve(r) ==
  /\ inbox[r] # <<>>
  /\ LET m == Msg(r) IN
       IF m.type = "store"
       THEN /\ value' = [value EXCEPT ![r] = Max(@, m.value)]
            /\ inbox' = [inbox EXCEPT ![r] = Tail(@), ![m.from] = Append(@, [type |-> "stored", id |-> m.id])]
       ELSE /\ inbox' = [inbox EXCEPT ![r] = Tail(@), ![Reader] = Append(@, [type |-> "loaded", id |-> m.id, value |-> value[r]])]
            /\ UNCHANGED value
  /\ UNCHANGED <<wid, wacks, reader, todo>>

Drop(m) == inbox' = [inbox EXCEPT ![m] = Tail(@)] /\ UNCHANGED todo

StartWriter ==
  /\ wid = 0
  /\ wid' = 1
  /\ Begin(Writer, FALSE, Store(Writer, 1, 1))
  /\ UNCHANGED <<value, wacks, reader>>

WriterStored ==
  /\ todo[Writer] = <<>> /\ inbox[Writer] # <<>>
  /\ IF Msg(Writer).id # wid THEN Drop(Writer) /\ UNCHANGED <<wid, wacks>>
     ELSE IF (wacks + 1) * 2 <= N THEN Drop(Writer) /\ wacks' = wacks + 1 /\ UNCHANGED wid
     ELSE /\ wid' = wid + 1 /\ wacks' = 0
          /\ IF wid < Writes THEN Begin(Writer, TRUE, Store(Writer, wid + 1, wid + 1)) ELSE Drop(Writer)
  /\ UNCHANGED <<value, reader>>

(* The main machine makes the reader last *)
MakeReader == at = "none" /\ at' = "new" /\ UNCHANGED <<value, wid, wacks, id, acks, best, last, inbox, todo>>

StartReader ==
  /\ at = "new"
  /\ at' = "loading" /\ id' = 1
  /\ Begin(Reader, FALSE, Load(1))
  /\ UNCHANGED <<value, wid, wacks, acks, best, last>>

ReaderLoaded ==
  /\ at = "loading"
  /\ IF Msg(Reader).id # id THEN Drop(Reader) /\ UNCHANGED reader
     ELSE LET v == Max(best, Msg(Reader).value) IN
          /\ best' = v
          /\ IF (acks + 1) * 2 <= N THEN Drop(Reader) /\ acks' = acks + 1 /\ UNCHANGED <<at, last>>
             ELSE /\ at' = "storing" /\ acks' = 0 /\ last' = Max(last, v)
                  /\ Begin(Reader, TRUE, Store(Reader, id, v))
          /\ UNCHANGED id
  /\ UNCHANGED <<value, wid, wacks>>

ReaderStored ==
  /\ at = "storing"
  /\ IF Msg(Reader).id # id THEN Drop(Reader) /\ UNCHANGED reader
     ELSE IF (acks + 1) * 2 <= N THEN Drop(Reader) /\ acks' = acks + 1 /\ UNCHANGED <<at, id, best, last>>
     ELSE /\ acks' = 0 /\ best' = 0
          /\ IF id < Reads
             THEN at' = "loading" /\ id' = id + 1 /\ Begin(Reader, TRUE, Load(id + 1)) /\ UNCHANGED last
             ELSE at' = "done" /\ id' = 0 /\ last' = 0 /\ Drop(Reader)
  /\ UNCHANGED <<value, wid, wacks>>

ReaderIgnores ==
  /\ todo[Reader] = <<>> /\ inbox[Reader] # <<>>
  /\ at = "done" \/ Msg(Reader).type # (IF at = "loading" THEN "loaded" ELSE "stored")

(* The writer sends nothing in this step, so the reader can wait for it *)
WriterQuiet ==
  /\ todo[Writer] = <<>> /\ inbox[Writer] # <<>>
  /\ Msg(Writer).id # wid \/ (wacks + 1) * 2 <= N \/ wid >= Writes

Next ==
  IF ReaderIgnores THEN Drop(Reader) /\ UNCHANGED <<value, wid, wacks, reader>>
  ELSE \/ MakeReader
       \/ Send(Writer) \/ Send(Reader)
       \/ \E r \in Replica : Serve(r)
       \/ StartWriter \/ WriterStored
       \/ /\ ~WriterQuiet
          /\ \/ StartReader
             \/ todo[Reader] = <<>> /\ inbox[Reader] # <<>> /\ (ReaderLoaded \/ ReaderStored)
Spec == Init /\ [][Next]_vars

(* No read finds an older value than the read before *)
Safe == at = "storing" => best = last
=============================================================================
