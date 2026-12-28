// Slush.tla as P: a Node machine per node, holding both of its processes (SlushLoop and SlushQuery share pick[node],
// which only they write once it is set), and a Client machine (ClientRequest). A node's colour is pick[node], None
// for NoColor. Uncoloured, it takes the colour of the first eAssign or eQuery, then runs SlushIterationCount rounds:
// it asks SampleSetSize other nodes their colour (one eQuery a step, sampled without repeats) and, once all answered,
// flips to Red or Blue at PickFlipThreshold answers. A queried node answers its colour, adopting the asker's if it has
// none. P differs: TLA's sampleSet is sent in one step, here one a step; the client assigns each node once, in any
// order, and a coloured node ignores it; the termination messages that stop TLA's query processes aren't needed, as a
// node answers queries until the run ends. Nodes announce each round's tally for PTst.

enum Color { None, Red, Blue }

event eAssign: (color: Color);
event eQuery: (from: Node, color: Color);
event eReply: (from: Node, color: Color);
event eSample; // a node's next query of its round
event eStep;   // the client's next assignment
event eTally: (n: Node, round: int, sample: set[machine], was: Color, red: int, blue: int, color: Color);
event eFinished: (n: Node);

pure nodes(): set[machine];
pure K(): int;    // SampleSetSize
pure T(): int;    // PickFlipThreshold
pure Iter(): int; // SlushIterationCount
init-condition forall (m: machine) :: m in nodes() == m is Node;
// a sample of none would wait for no answer; every cfg samples 1 or 2, fewer than the other nodes
init-condition K() >= 1 && T() >= 0 && Iter() >= 0 && sizeof(nodes()) > K();
// what that gives: there are nodes, and each has another to ask
init-condition exists (n: Node) :: true;
init-condition forall (n: Node) :: exists (m: Node) :: m != n;

machine Node {
    var color: Color;
    var round: int;            // loopVariant
    var sample: set[machine];  // sampleSet, as asked so far
    var unasked: set[machine]; // the other nodes not yet asked this round
    var asked: int;
    var heard: set[machine];   // who answered this round
    var red: int;
    var blue: int;
    start state Start {
        defer eAssign, eQuery;
        entry {
            color = None;
            round = 0;
            goto Uncoloured;
        }
    }
    state Uncoloured { // RequireColorAssignment
        on eAssign do (m: (color: Color)) {
            color = m.color;
            Begin();
        }
        on eQuery do (m: (from: Node, color: Color)) { // RespondToQueryMessage with Pick = NoColor
            color = m.color;
            send m.from, eReply, (from = this, color = color);
            Begin();
        }
    }
    state Polling {
        ignore eAssign;
        on eQuery do (m: (from: Node, color: Color)) {
            send m.from, eReply, (from = this, color = color);
        }
        on eSample do { // QuerySampleSet, one node a step
            var p: machine;
            p = choose(unasked);
            unasked -= (p);
            sample += (p);
            asked = asked + 1;
            send p, eQuery, (from = this, color = color);
            if (asked < K() && sizeof(unasked) > 0) { // TLA's with blocks on no sample of size K
                send this, eSample;
            }
        }
        on eReply do (m: (from: Node, color: Color)) { // TallyQueryReplies once all answered
            var was: Color;
            heard += (m.from);
            if (m.color == Red) {
                red = red + 1;
            } else {
                blue = blue + 1;
            }
            if (asked == K() && heard == sample) {
                was = color;
                if (red >= T()) {
                    color = Red;
                } else if (blue >= T()) {
                    color = Blue;
                }
                round = round + 1;
                announce eTally, (n = this, round = round, sample = sample, was = was, red = red, blue = blue,
                    color = color);
                Begin();
            }
        }
    }
    state Done {
        ignore eAssign;
        on eQuery do (m: (from: Node, color: Color)) {
            send m.from, eReply, (from = this, color = color);
        }
    }
    fun Begin() { // ExecuteSlushLoop
        if (round < Iter()) {
            sample = default(set[machine]);
            heard = default(set[machine]);
            unasked = nodes();
            unasked -= (this);
            asked = 0;
            red = 0;
            blue = 0;
            send this, eSample;
            goto Polling;
        } else {
            announce eFinished, (n = this,);
            goto Done;
        }
    }
}

machine Client {
    var left: set[machine];
    start state Start {
        entry {
            left = nodes();
            send this, eStep;
            goto Assigning;
        }
    }
    state Assigning { // AssignColorToNode
        on eStep do {
            var n: machine;
            n = choose(left);
            left -= (n);
            if ($) {
                send n, eAssign, (color = Red,);
            } else {
                send n, eAssign, (color = Blue,);
            }
            if (sizeof(left) > 0) {
                send this, eStep;
            } else {
                goto Assigned;
            }
        }
    }
    state Assigned {}
}

Lemma setup {
    invariant consts: K() >= 1 && Iter() >= 0;
    invariant node_set: forall (m: machine) :: m in nodes() == m is Node;
    invariant others: (exists (n: Node) :: true) && forall (n: Node) :: exists (m: Node) :: m != n;
}
// The client assigns each node once: what is left are nodes, and its next step has one to take
Lemma client {
    invariant left_nodes: forall (c: Client, m: machine) :: !(c is Start) && m in c.left ==> m is Node;
    invariant step_pending: forall (e: eStep, c: Client) :: inflight e && e targets c ==> c is Assigning &&
        exists (m: machine) :: m in c.left;
    invariant step_one: forall (e: eStep, f: eStep, c: Client) :: inflight e && inflight f && e targets c &&
        f targets c ==> e == f;
}
Lemma routing {
    invariant assign_to: forall (e: eAssign, m: machine) :: sent e && e targets m ==> m is Node && e.color != None;
    invariant query_to: forall (e: eQuery, m: machine) :: sent e && e targets m ==> m is Node && e.from is Node &&
        e.color != None;
    invariant reply_to: forall (e: eReply, m: machine) :: sent e && e targets m ==> m is Node && e.from is Node &&
        e.color != None;
    invariant sample_to: forall (e: eSample, m: machine) :: sent e && e targets m ==> m is Node;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Client;
}
// A polling node's round: what it asked and heard are other nodes, those heard were asked, those asked are no longer
// unasked
Lemma rounds {
    invariant uncoloured: forall (n: Node) :: n is Uncoloured ==> n.round == 0;
    invariant coloured: forall (n: Node) :: (n is Polling || n is Done) ==> n.color != None && 0 <= n.round &&
        n.round <= Iter();
    invariant polling: forall (n: Node) :: n is Polling ==> n.round < Iter() && 0 <= n.asked && n.asked <= K() &&
        !(n in n.unasked) && !(n in n.sample);
    invariant asked_heard: forall (n: Node, m: Node) :: n is Polling && m in n.heard ==> m in n.sample;
    invariant asked_not_unasked: forall (n: Node, m: Node) :: n is Polling && m in n.sample ==> !(m in n.unasked);
    invariant sampled_nodes: forall (n: Node, m: machine) :: n is Polling && (m in n.sample || m in n.unasked) ==>
        m is Node;
}
// One request at a time: a node's next query is one eSample; a query of its round and the answer to it are never both
// in flight, nor two of either
Lemma requests {
    invariant sample_pending: forall (e: eSample, n: Node) :: inflight e && e targets n ==> n is Polling &&
        n.asked < K() && exists (m: machine) :: m in n.unasked;
    invariant sample_one: forall (e: eSample, f: eSample, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant query_pending: forall (e: eQuery, n: Node, m: Node) :: inflight e && e.from == n && e targets m ==>
        n is Polling && m in n.sample && !(m in n.heard);
    invariant query_one: forall (e: eQuery, f: eQuery, m: Node) :: inflight e && inflight f && e.from == f.from &&
        e targets m && f targets m ==> e == f;
    invariant query_or_reply: forall (e: eQuery, f: eReply, n: Node, m: Node) :: inflight e && inflight f &&
        e.from == n && e targets m && f.from == m && f targets n ==> false;
}
// TypeInvariant: pick is a colour or NoColor (P's type), and every message is one of Message: a query from a node's
// loop to another's, its answer back, each with a colour
Theorem TypeInvariant {
    invariant colours: forall (e: eQuery) :: inflight e ==> e.color != None && e.from is Node;
    invariant answers: forall (e: eReply) :: inflight e ==> e.color != None && e.from is Node;
}
// What the tally counts: an answer to a polling node comes from a node it asked and hasn't heard, one from each
Theorem Tally {
    invariant reply_pending: forall (e: eReply, n: Node) :: inflight e && e targets n ==> n is Polling &&
        e.from in n.sample && !(e.from in n.heard);
    invariant reply_one: forall (e: eReply, f: eReply, n: Node) :: inflight e && inflight f && e.from == f.from &&
        e targets n && f targets n ==> e == f;
}

// SlushSmall.cfg: INVARIANTS TypeInvariant, 3 nodes, 1 round, samples of 2, threshold 2; here any sizes. Tally is what
// TLA's counts over PendingQueryReplyMessage mean; the flip by threshold is a step's effect, checked by PTst's Tallies.
// Termination isn't checked by any cfg; PTst checks it.
Proof SlushSmall_cfg {
    prove setup, client, routing, rounds, requests, TypeInvariant, Tally;
}
// SlushMedium.cfg: as SlushSmall, 4 rounds, samples of 1, threshold 1
Proof SlushMedium_cfg {
    prove setup, client, routing, rounds, requests, TypeInvariant, Tally;
}
// SlushLarge.cfg: as SlushSmall, 4 nodes
Proof SlushLarge_cfg {
    prove setup, client, routing, rounds, requests, TypeInvariant, Tally;
}
