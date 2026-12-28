// 2PCwithBTM.cfg's world: 3 RMs, the TM and the BTM, and the board they share
machine Main {
    start state Init {
        entry { new Board(); new RM(); new RM(); new RM(); new Manager(); new Manager(); }
    }
}

test tc2PCwithBTM [main=Main]: { Main, Board, RM, Manager };
