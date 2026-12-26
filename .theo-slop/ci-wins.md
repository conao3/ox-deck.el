# CI execution time

**0 verified wins. 0 execution seconds claimed.** Queue time excluded.
No workflow or lockfile edits. WORKFLOW_ACTIONS_LOCK_NEEDED: no

The sole workflow, test.yml, cancels superseded runs by workflow and ref.
Emacs 30.1, 31.1 and snapshot each execute one make test. The two test
steps have complementary conditions, so merging them saves 0 test
invocations and 0 test seconds. Each invocation builds once via Keg.
The three release tags match actions.lock.

There is no explicit dependency cache or job timeout. A timeout limits
stalls and saves 0 seconds on successful runs below the limit. No Nix or
Cargo build, forced serial job limit or explicit tool compilation appears
in the workflow. Keg resolves development dependencies including Cort.
Measure cold installation against restore and save costs per Emacs version
before introducing a cache. The local 1.057 s median covers Emacs startup
and Cort only. It cannot establish hosted setup or cache savings.
