// A test can put another machine in the place of one: the same program, with and without the bug.
// want: good: proven
// want: broken: BUG assertion failed: wrong answer
event eAsk: machine; event eAnswer: int;
interface IServer() receives eAsk;
machine Server { start state S { on eAsk do (m: machine) { send m, eAnswer, 42; } } }
machine Broken { start state S { on eAsk do (m: machine) { send m, eAnswer, 41; } } }
machine M { start state S { entry { send new IServer(), eAsk, this; } on eAnswer do (n: int) { assert n == 42, "wrong answer"; } } }
test good [main=M]: { M, Server -> IServer };
test broken [main=M]: { M, Broken -> IServer };
