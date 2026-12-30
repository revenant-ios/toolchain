# Cache and package folders

Where revenant keeps what it builds and what it downloads outside the checkouts, and what removes each. The packages
are xmake's own; revenant adds a cache folder per checkout, the emulator's folders in it, and one variable that names the
folder the analysis reads the SDK's packages from. The folders are listed in [the machine guide](../../guides/machine.md#what-lives-where).

## What is kept

| What | Where | Removed by |
| --- | --- | --- |
| the installed packages | xmake's global folder: `XMAKE_GLOBALDIR` when it is set, otherwise xmake's own default | nothing in this repository; by hand |
| the cache folder of a checkout | `.cache` of the working tree the command runs in, or `REVENANT_CACHE` | nothing in this repository; by hand |
| the emulator's golden images | `.cache/emulator/golden.noindex/`, one for each device and build | the next one of the same device and build replaces it; `xmake emulate clean -a` |
| the emulator's images | `.cache/emulator/images.noindex/`, one for each port, device and build | the next install replaces it; `xmake emulate clean` for this port's, and with `-a` every image and golden image |
| build output | the `build/` and `.xmake/` folders of a checkout and of each worktree | by hand |

## One set of packages per machine

- A package is installed where xmake's global folder is. Checkouts and worktrees that do not set `XMAKE_GLOBALDIR` share
  that one folder, and an install is keyed by its xmake build hash ([packages](packages.md#the-build-hash)).
- A task that must not share packages sets `XMAKE_GLOBALDIR` to an empty folder of its own. It then builds its own
  packages, from the network if they are not yet downloaded.

## The cache folder

- `REVENANT_CACHE` names the cache folder; relative paths are made absolute. Without it, the folder is `.cache` in the
  working tree the command runs in, so a linked worktree keeps its own.
- The emulator keeps its folders in it: `emulator/` holds the golden images and the images of each device, and
  `emulator-slots/` holds the slots of the boots that run at once. `REVENANT_EMULATOR_ROOT` moves the emulator's folder.
- `REVENANT_STORE` names an absolute folder that holds `xmake-global`. The analysis cache reads the SDK packages from
  `xmake-global/.xmake/packages/i/iphoneos-sdk` under it. It defaults to the cache folder, and a relative value is refused.
