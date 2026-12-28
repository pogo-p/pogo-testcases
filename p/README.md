# P's own tests

Copied from [p-org/P](https://github.com/p-org/P) at commit `05038c898acb9a0e25e6c6d878df3111e883991e` (2026-11-26), under its MIT
licence (`LICENSE.txt`; `Tutorial/6_Raft/LICENSE` for the Raft tutorial). Never edited; only the `.gitignore` files are left out.

- `RegressionTests/<feature>/<expectation>/<test>/*.p`: a program each. The folder says what is true of it: `Correct` (no test finds a
  bug), `DynamicError` (a test does), `StaticError` (it has an error, so it doesn't load).
- `Tutorial/`: P's tutorial models.

Three files here are ours: `corrections.tsv` has the programs whose folder is wrong about them, and why; `tutorials.tsv` has the tutorials that
`pogo check` runs, and which of their tests have a bug; `proofs.tsv` has those in `Tutorial/Advanced`, for `pogo verify`, and what of their proofs
doesn't hold. `PriorityQueue` calls C# code, which pogo doesn't run.
