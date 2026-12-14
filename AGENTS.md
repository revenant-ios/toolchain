# toolchain

The toolchain builds modern apps for old iOS devices with xmake. It is the `revenant` xmake addon, a package
repository (`packages/<letter>/<name>/`) and the test root of the toolchain. Docs: `docs/README.md` of revenant.

## Build and check

- Use the released xmake (`set_xmakever` in `xmake.lua`): `xmake f -P . -p iphoneos -a armv7`, then `xmake build -P . <target>`.
  Packages install where xmake puts them (`~/.xmake`, or `XMAKE_GLOBALDIR`).
- Host tests: `xmake test -P .`. Before them `xmake show -P .` must print `plat: macosx`, else `xmake f -P . -c`.
  `nothing to test` with exit 0 is not a pass.
- Device, emulator or firmware tests: `xmake f -P . --tests=device`.
- Before every push, the host tests pass.

## Layout

- The repository root is the toolchain: `includes/`, `modules/`, `neon/`, `packages/`, `plugins/`, `rules/`, `src/`,
  `tests/`, `toolchains/`, `tools/`, `xmake.lua`.
- Docs are in `docs/<tutorials|guides|reference|explanation>/toolchain/`.
- Third-party code is a package, `packages/<letter>/<name>/`, pinned by url and commit or checksum, never a committed
  copy. Packages that need platform frameworks or the revenant runtime live in revenant, not here.
- A package that revenant owns is requested as `revenant@<name>`; a package of this repository is requested as
  `toolchain@<name>`.

## Code

- Speed and memory on the A5 are correctness: a hot-path change carries a before and after measurement.
- Fix the cause where it is: no stubs, hard-coded answers, special cases for one test, silenced errors or loosened checks.
- Source files carry no comments, except licence notices and lines a tool reads.
- Upstream build scripts run as shipped and are never ported. Every upstream is pinned to an exact version.
- Reuse open-source code only under MIT, BSD, Apache-2.0, zlib or public domain, with its licence in `LICENSES/` and
  `REUSE.toml`. GPL, LGPL and leaked code is read, never copied.

## Git

- No rebase, amend, reset, stash or force push. Commit messages are in English.
- A branch is short-lived: merged or deleted, local and remote, with its worktree, in one step.
- Nothing personal or secret is committed. Tracked files hold no path of this machine.

## Machine

- Stop only processes you started, by pid. Volumes, partitions, quotas and system settings change only after the
  owner's explicit yes.
- Scratch goes to `.cache/scratch/<task>/`, worktrees to `.claude/worktrees/<task>/`. Tests never use `/tmp`.
