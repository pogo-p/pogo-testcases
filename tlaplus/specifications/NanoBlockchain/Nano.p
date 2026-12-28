// Nano.tla (the original Nano block lattice) as P, as MCNano.tla model-checks it: a Node machine per node, its ledger
// distributedLedger[node] and its received set; a Hasher machine is hashFunction, giving a block its hash, the same
// one again for the same block, until hashes() run out, and no genesis once a hash is given (lastHash isn't NoHash).
// A node creates a block (genesis, open, send, receive or change) with TLA's checks against its ledger, has it
// hashed, signs the hash and sends it to every node's received set, the genesis block to every ledger at once. It
// processes a received block with TLA's checks, its signature's included, and confirms it. P differs: a key pair is
// one number (KeyPair is CHOOSE'd: any bijection is a renaming), keyOf(node) Ownership; a block travels with its
// hash; a ledger entry keeps whose account it is and its balance, PublicKeyOf and BalanceAt, which TLA works out down
// the chain each time; a block confirmed already isn't again.

enum tKind { GENESIS, SEND, OPEN, RECEIVE, CHANGE }
type tBlock = (kind: tKind, account: int, balance: int, previous: int, destination: int, source: int, rep: int);
type tSigned = (block: tBlock, hash: int, sigHash: int, signer: int);  // SignHash(hash, signer)
type tEntry = (block: tBlock, sigHash: int, signer: int, owner: int, funds: int); // owner, funds: whose, how much

event eHash: (n: Node, block: tBlock);
event eHashed: (hash: int); // 0: none
event eBlock: (b: tSigned);
event eGenesis: (b: tSigned);
event eStep;
event eProcess: (b: tSigned);
event eCreate;
event eConfirmed: (n: Node, hash: int, e: tEntry); // told to specs

pure nodes(): set[machine];
pure hasher(): Hasher;
pure hashes(): int;
pure nkeys(): int;
pure keyOf(n: machine): int;
pure genesis(): int; // GenesisBalance
init-condition forall (m: machine) :: m in nodes() == m is Node;
init-condition hasher() is Hasher && forall (h: Hasher) :: h == hasher();
init-condition 1 <= nkeys() && nkeys() <= 100 && 0 <= genesis() && genesis() <= 100;
init-condition 1 <= hashes() && hashes() <= 100;
init-condition forall (n: Node) :: 1 <= keyOf(n) && keyOf(n) <= nkeys();

machine Hasher {
    var blocks: map[int, tBlock]; // hashFunction, where defined
    var next: int;                // the next hash to give

    start state Start {
        defer eHash;
        entry {
            blocks = default(map[int, tBlock]);
            next = 1;
            goto Serving;
        }
    }
    state Serving {
        on eHash do (m: (n: Node, block: tBlock)) { // CalculateHash
            var h: int;
            var found: int;
            foreach (h in keys(blocks))
                invariant found != 0 ==> found in blocks && blocks[found] == m.block;
            {
                if (blocks[h] == m.block) {
                    found = h;
                }
            }
            if (m.block.kind == GENESIS && next > 1) {
                found = 0;
            } else if (found == 0 && next <= hashes()) {
                found = next;
                blocks[next] = m.block;
                next = next + 1;
            }
            send m.n, eHashed, (hash = found,);
        }
    }
}

machine Node {
    var ledger: map[int, tEntry];
    var received: set[tSigned];
    var asked: tBlock; // the block being hashed

    start state Start {
        entry {
            ledger = default(map[int, tEntry]);
            received = default(set[tSigned]);
            send this, eStep;
            goto Idle;
        }
    }
    state Idle {
        on eBlock do (m: (b: tSigned)) { received += (m.b); }
        on eGenesis do (m: (b: tSigned)) { Genesis(m.b); }
        on eStep do {
            if (received != default(set[tSigned]) && $) {
                send this, eProcess, (b = choose(received),);
            } else {
                send this, eCreate;
            }
        }
        on eProcess do (m: (b: tSigned)) { // ProcessBlock
            if (Process(m.b)) {
                received -= (m.b);
            }
            send this, eStep;
        }
        on eCreate do { // CreateBlock
            if (Create()) {
                send hasher(), eHash, (n = this, block = asked);
                goto Hashing;
            }
            send this, eStep;
        }
    }
    state Hashing {
        defer eBlock, eGenesis;
        on eHashed do (m: (hash: int)) {
            var o: machine;
            var b: tSigned;
            if (m.hash != 0) {
                b = (block = asked, hash = m.hash, sigHash = m.hash, signer = keyOf(this));
                foreach (o in nodes())
                    invariant forall new (e: event) :: (asked.kind == GENESIS && e is eGenesis) ||
                        (asked.kind != GENESIS && e is eBlock);
                    invariant forall new (e: eBlock) :: e.b == b;
                    invariant forall new (e: eGenesis) :: e.b == b;
                    invariant forall new (e: event) :: forall (t: machine) :: e targets t ==> t is Node;
                {
                    if (asked.kind == GENESIS) {
                        send o, eGenesis, (b = b,);
                    } else {
                        send o, eBlock, (b = b,);
                    }
                }
            }
            send this, eStep;
            goto Idle;
        }
    }

    // CreateBlock: picks a block TLA's checks allow, into asked; false if what it picked isn't one
    fun Create(): bool {
        var me: int;
        var prev: int;
        var src: int;
        me = keyOf(this);
        if (ledger == default(map[int, tEntry])) { // CreateGenesisBlock
            asked = (kind = GENESIS, account = me, balance = genesis(), previous = 0, destination = 0, source = 0,
                rep = 0);
            return true;
        }
        src = choose(keys(ledger));
        if ($) { // CreateOpenBlock
            if (ledger[src].block.kind == SEND && ledger[src].block.destination == me) {
                asked = (kind = OPEN, account = me, balance = 0, previous = 0, destination = 0, source = src,
                    rep = choose(nkeys()) + 1);
                return true;
            }
            return false;
        }
        prev = choose(keys(ledger));
        if (ledger[prev].owner != me) {
            return false;
        }
        if ($) { // CreateSendBlock
            asked = (kind = SEND, account = 0, balance = choose(genesis() + 1), previous = prev,
                destination = choose(nkeys()) + 1, source = 0, rep = 0);
            return asked.balance <= ledger[prev].funds;
        }
        if ($) { // CreateReceiveBlock
            if (ledger[src].block.kind == SEND && ledger[src].block.destination == me) {
                asked = (kind = RECEIVE, account = 0, balance = 0, previous = prev, destination = 0, source = src,
                    rep = 0);
                return true;
            }
            return false;
        }
        asked = (kind = CHANGE, account = 0, balance = 0, previous = prev, destination = 0, source = 0,
            rep = choose(nkeys()) + 1); // CreateChangeRepBlock
        return true;
    }

    // ProcessOpenBlock, ProcessSendBlock, ProcessReceiveBlock, ProcessChangeRepBlock: false if TLA's checks fail
    fun Process(b: tSigned): bool {
        var k: tBlock;
        var h: int;
        var owner: int;
        var funds: int;
        k = b.block;
        if (b.hash in ledger || b.sigHash != b.hash) {
            return false;
        }
        if (k.kind == OPEN) {
            if (!(k.source in ledger) || ledger[k.source].block.kind != SEND ||
                    ledger[k.source].block.destination != k.account || b.signer != k.account) {
                return false;
            }
            foreach (h in keys(ledger)) { // IsAccountOpen
                if ((ledger[h].block.kind == GENESIS || ledger[h].block.kind == OPEN) &&
                        ledger[h].block.account == k.account) {
                    return false;
                }
            }
            Confirm(b, k.account, Value(k.source));
            return true;
        }
        if (k.kind == GENESIS || !(k.previous in ledger) || b.signer != ledger[k.previous].owner) {
            return false;
        }
        owner = ledger[k.previous].owner;
        funds = ledger[k.previous].funds;
        if (k.kind == SEND) {
            if (k.balance > funds) {
                return false;
            }
            funds = k.balance;
        } else if (k.kind == RECEIVE) {
            if (!(k.source in ledger) || ledger[k.source].block.kind != SEND ||
                    ledger[k.source].block.destination != owner) {
                return false;
            }
            foreach (h in keys(ledger)) { // IsSendReceived
                if ((ledger[h].block.kind == OPEN || ledger[h].block.kind == RECEIVE) &&
                        ledger[h].block.source == k.source) {
                    return false;
                }
            }
            funds = funds + Value(k.source);
        }
        Confirm(b, owner, funds);
        return true;
    }
    fun Value(s: int): int { // ValueOfSendBlock
        var prev: int;
        prev = ledger[s].block.previous;
        if (!(prev in ledger)) {
            return 0;
        }
        return ledger[prev].funds - ledger[s].block.balance;
    }
    fun Genesis(b: tSigned) {
        if (!(b.hash in ledger)) {
            Confirm(b, b.block.account, b.block.balance);
        }
    }
    fun Confirm(b: tSigned, owner: int, funds: int) {
        ledger[b.hash] = (block = b.block, sigHash = b.sigHash, signer = b.signer, owner = owner, funds = funds);
        announce eConfirmed, (n = this, hash = b.hash, e = ledger[b.hash]);
    }
}

Lemma setup {
    invariant nodes: forall (m: machine) :: m in nodes() == m is Node;
    invariant one_hasher: hasher() is Hasher && forall (h: Hasher) :: h == hasher();
    invariant hash_to: forall (e: eHash, m: machine) :: sent e && e targets m ==> m is Hasher;
    invariant hashed_to: forall (e: eHashed, m: machine) :: sent e && e targets m ==> m is Node;
    invariant block_to: forall (e: eBlock, m: machine) :: sent e && e targets m ==> m is Node;
    invariant genesis_to: forall (e: eGenesis, m: machine) :: sent e && e targets m ==> m is Node;
    invariant step_to: forall (e: eStep, m: machine) :: sent e && e targets m ==> m is Node;
    invariant process_to: forall (e: eProcess, m: machine) :: sent e && e targets m ==> m is Node;
    invariant create_to: forall (e: eCreate, m: machine) :: sent e && e targets m ==> m is Node;
    invariant sizes: 1 <= nkeys() && nkeys() <= 100 && 0 <= genesis() && genesis() <= 100 && 1 <= hashes() &&
        hashes() <= 100;
    invariant owned: forall (n: Node) :: 1 <= keyOf(n) && keyOf(n) <= nkeys();
}
// A node's one next step at a time: to step, process, create, or have a block hashed
Lemma steps {
    invariant step: forall (e: eStep, n: Node) :: inflight e && e targets n ==> n is Idle;
    invariant process: forall (e: eProcess, n: Node) :: inflight e && e targets n ==> n is Idle && e.b in n.received;
    invariant create: forall (e: eCreate, n: Node) :: inflight e && e targets n ==> n is Idle;
    invariant step_one: forall (e: eStep, f: eStep, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant process_one: forall (e: eProcess, f: eProcess, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant create_one: forall (e: eCreate, f: eCreate, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant step_process: forall (e: eStep, f: eProcess, n: Node) :: inflight e && inflight f && e targets n ==>
        !(f targets n);
    invariant step_create: forall (e: eStep, f: eCreate, n: Node) :: inflight e && inflight f && e targets n ==>
        !(f targets n);
    invariant process_create: forall (e: eProcess, f: eCreate, n: Node) :: inflight e && inflight f &&
        e targets n ==> !(f targets n);
}
// A node hashes one block at a time
Lemma hashing {
    invariant asking: forall (e: eHash) :: inflight e ==> e.n is Hashing && e.block == e.n.asked;
    invariant genesis: forall (n: Node) :: n is Hashing && n.asked.kind == GENESIS ==> n.asked.account == keyOf(n);
    invariant answer: forall (e: eHashed, n: Node) :: inflight e && e targets n ==> n is Hashing;
    invariant one: forall (e: eHash, d: eHashed) :: inflight e && inflight d ==> !(d targets e.n);
    invariant hash_one: forall (e: eHash, f: eHash) :: inflight e && inflight f && e.n == f.n ==> e == f;
    invariant hashed_one: forall (e: eHashed, f: eHashed, n: Node) :: inflight e && inflight f && e targets n &&
        f targets n ==> e == f;
    invariant waiting: forall (n: Node, e: eStep, p: eProcess, c: eCreate) :: n is Hashing ==>
        !(inflight e && e targets n) && !(inflight p && p targets n) && !(inflight c && c targets n);
    invariant boot: forall (e: eHashed) :: hasher() is Start ==> !inflight e;
    invariant given: forall (e: eHashed, n: Node) :: inflight e && e targets n && e.hash != 0 ==>
        e.hash in hasher().blocks && hasher().blocks[e.hash] == n.asked;
}
// The hash function: a hash, once given, is its block's for good; a signed block's hash is its block's
Lemma hashes {
    invariant below: forall (h: int) :: !(hasher() is Start) && h in hasher().blocks ==> 1 <= h && h < hasher().next;
    invariant next: !(hasher() is Start) ==> 1 <= hasher().next;
    invariant block: forall (e: eBlock) :: inflight e ==> !(hasher() is Start) && e.b.hash in hasher().blocks &&
        hasher().blocks[e.b.hash] == e.b.block && e.b.block.kind != GENESIS;
    invariant genesis: forall (e: eGenesis) :: inflight e ==> !(hasher() is Start) &&
        e.b.hash in hasher().blocks && hasher().blocks[e.b.hash] == e.b.block && e.b.block.kind == GENESIS &&
        e.b.sigHash == e.b.hash && e.b.signer == e.b.block.account;
    invariant received: forall (n: Node, b: tSigned) :: !(n is Start) && b in n.received ==> !(hasher() is Start) &&
        b.hash in hasher().blocks && hasher().blocks[b.hash] == b.block && b.block.kind != GENESIS;
    invariant ledger: forall (n: Node, h: int) :: !(n is Start) && h in n.ledger ==> !(hasher() is Start) &&
        h in hasher().blocks && hasher().blocks[h] == n.ledger[h].block;
}
// PublicKeyOf: a genesis or open block is its account's, any other its previous block's, which is confirmed too
Lemma chain {
    invariant opened: forall (n: Node, h: int) :: !(n is Start) && h in n.ledger &&
        (n.ledger[h].block.kind == GENESIS || n.ledger[h].block.kind == OPEN) ==>
        n.ledger[h].owner == n.ledger[h].block.account;
    invariant linked: forall (n: Node, h: int) :: !(n is Start) && h in n.ledger &&
        n.ledger[h].block.kind != GENESIS && n.ledger[h].block.kind != OPEN ==>
        n.ledger[h].block.previous in n.ledger &&
        n.ledger[n.ledger[h].block.previous].owner == n.ledger[h].owner;
}
// SafetyInvariant (CryptographicInvariant): every confirmed block is signed, over its hash, by the key of the
// account it is on
Theorem SafetyInvariant {
    invariant signed: forall (n: Node, h: int) :: !(n is Start) && h in n.ledger ==>
        n.ledger[h].signer == n.ledger[h].owner && n.ledger[h].sigHash == h;
}

// MCNano{Small,Medium,Large}.cfg: INVARIANTS TypeInvariant and SafetyInvariant, two nodes and keys, 3, 4 or 5 hashes,
// GenesisBalance 3; the proof is for any. TypeInvariant is P's typing and the hash function's lemma above.
Proof MCNanoSmall_cfg {
    prove setup, steps, hashing, hashes, chain, SafetyInvariant;
}
Proof MCNanoMedium_cfg {
    prove setup, steps, hashing, hashes, chain, SafetyInvariant;
}
Proof MCNanoLarge_cfg {
    prove setup, steps, hashing, hashes, chain, SafetyInvariant;
}
