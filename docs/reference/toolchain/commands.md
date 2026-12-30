# Commands

The xmake verbs the toolchain adds, their options and defaults, the verdicts and files of an emulated run, and the environment variables the toolchain reads. The verbs are plugins under `plugins/`. Run them from a port's folder, with `xmake`; the revenant checkout itself is built with `xmake`.

## Build and package

| Command | What it does |
| --- | --- |
| `xmake` | Builds. Every binary is checked as it links. |
| `xmake deb` | Stages the package, strips, signs, and writes `build/<Package>_<Version>_<Architecture>.deb`. A target with several `apple.architectures` is built for each slice and the bundles are merged by the toolchain: the Mach-O binaries are merged into one fat file, and every file but a `.plist` has to be the same in every slice. |
| `xmake where PACKAGE` | Prints the folder a required package is installed in. |
| `xmake compile-commands [-o FILE] [TARGETS]` | Writes `compile_commands.json` for the named targets. |
| `xmake check [--staged \| --changed] [NAMES]` | Runs the project's checks. `--staged` and `--changed` limit them to the staged or changed files. |
| `xmake check --install-hook` | Makes the git pre-commit hook run the staged checks. |
| `xmake swift-sdk [--packages=NAMES] DIRECTORY` | Writes `DIRECTORY/revenant-ios.artifactbundle`, a Swift SDK for `armv7-apple-ios6.0`. |
| `xmake bazel-toolchain [--platform=REQUIRES] [--platform-libraries=NAMES] [--metal-translator=REQUIRES] DIRECTORY WORKSPACE` | Writes into `DIRECTORY` a Bazel repository and `revenant.bazelrc`, with which the Bazel workspace `WORKSPACE` builds C, Objective-C and Swift for `armv7-apple-ios6.0`, and with `rules_apple` an application of them. |

## bazel-toolchain

The project it runs in needs `add_addons` for the toolchain and `add_repositories` for the toolchain's and revenant's
packages. The task writes `DIRECTORY/revenant-ios.project`, configures it for iphoneos armv7, which installs the packages,
writes the bundle with the flags the addon gives that project, and removes the project. The bundle links the compilers and
the linker of the installed packages, names the SDK in its package and the framework stubs in
`<xmake's global folder>/swift-sdk/<key>/`, so those packages and that folder have to stay in place. The stubs are not in
the bundle because `swift sdk install` moves it and SwiftPM takes no framework folder relative to it. It holds a copy of
revenant's NEON headers, which it adds through `includeSearchPaths`: they come as `-I`, not `-isystem`, and Swift sees them
too. It is made for this machine's copy of Apple's SDK and is not for publishing.

A package is built with the swift.org toolchain of the version of revenant's compiler as the host:

    swift sdk install DIRECTORY/revenant-ios.artifactbundle
    swift build --swift-sdk revenant-ios --build-system native

The bundle sets the deployment target 6.0, whatever the manifest declares, and no availability floor. It links the
packages `--packages` names, empty by default, which the project running `xmake swift-sdk` requires with `add_requires`,
with the flags the addon gives an xmake target for them. It finds them by the package's name, under any alias, and stops
when the project requires one of them twice. The program names those libraries by their install names under
`/private/var/revenant/lib/<package>/`, so the phone must have the packages installed; nothing copies them beside the program.

The program links the Swift runtime, libc++ and libc++abi as shared libraries by `@rpath`, and a debug build
`libswiftSwiftOnoneSupport.dylib` too. The toolset names the runtime with explicit `-l`, after the Backports and ahead
of the system frameworks, because `Foundation.tbd` of a current SDK declares the overlay's Swift symbols and iOS 6 has
none of them. It names every runtime library, as a copy marked `MH_DEAD_STRIPPABLE_DYLIB`, which `ld` records only when
the program takes a symbol from it; the copies, `liblinkonly_*.dylib` in the bundle's `link-only/`, are for linking
only and never go into the product. The `-l` flags the runtime's package gives an xmake target are left out:
SwiftPM searches the SDK first, whose stubs of the same names stand for libraries iOS 6 has not. The program's `LC_RPATH` entries are `/usr/lib/swift`, SwiftPM's `@loader_path` and
the bundle's `@loader_path/`. Of the last two, the dyld of iOS 6 expands only the form with the slash, to the folder of
the program. The build does not put the libraries there: whoever packages the product does.

## device

`xmake device [-d NAME] [-s SECONDS] [--keep] ACTION [ARGUMENTS]`

| Action | What it does |
| --- | --- |
| `install` | Builds and packages as `xmake deb` does, then installs the packages on the phone with `dpkg -i`. Refuses an application over one with another bundle identifier. |
| `uninstall [--keep]` | Removes the packages named. `--keep` leaves the shared runtime packages no program needs any more. |
| `log [TEXT]` | Reads the phone's log for `-s` seconds (default 15), filtered by `TEXT`. |
| `run COMMAND` | Runs a command on the phone. `-s` is read by `log` only. |
| `where` | Prints the phone the bound `device.env` names. |
| `list` | Lists the attached devices, with their UDID, product, iOS release and tunnel. |
| `runtimes` | Lists the Swift runtime each installed package links, and reports each package that links a runtime other than the one it is loaded with. `install` makes the same check after it installs. |

`-d NAME` picks `device.NAME.env`. The phone is named in that file by `DEVICE_HOST`, `DEVICE_PORT`, `DEVICE_UDID` and `DEVICE_PASSWORD`.

## emulate

`xmake emulate [-s SECONDS] [-t SECONDS] [-n NETWORK] [--scale N] [-k] ACTION [ARGUMENTS]`

| Option | Default | Meaning |
| --- | --- | --- |
| `-s`, `--seconds` | 60 | how long the command run may take to start; with `launch`, how long SpringBoard may take to accept the launch; with `until-exit`, how long the application may run from the moment it is frontmost (guest seconds) |
| `-t`, `--timeout` | 900 | how long a boot may go without output from the emulator before it is stopped; a whole boot may run ten times that |
| `-n`, `--network` | the target's `emulate.network`, else `isolated` | `isolated`, `loopback` or `host` |
| `--scale` | 10 | host seconds per guest second; see [the scale](../../explanation/toolchain/design.md#the-guest-clock) |
| `-k`, `--keep` | off | keeps the root filesystem a run booted, beside its log |
| `-a`, `--all` | off | with `clean`: every port's images and every golden image |

| Action | What it does |
| --- | --- |
| `install` | Puts the packages the port builds into the image of the emulated device, and runs their maintainer scripts against it. |
| `run COMMAND` | Starts `COMMAND` in a fresh clone of the image and reports a verdict. |
| `launch BUNDLE-ID [STEP ...]` | Installs, registers the application with SpringBoard, has SpringBoard launch it, and keeps its output and a snapshot. Steps follow the identifier: `tap X Y`, `drag X1 Y1 X2 Y2` (in points), `home`, `until-exit`. |
| `debug COMMAND` | Starts `COMMAND` as the guest's first process under the emulator's debugger, and prints where it stopped. |
| `log [TEXT]` | Prints what the last run wrote, filtered by `TEXT`. |
| `shot [FILE]` | Copies the last frame. |
| `clean` | Removes this port's images, or every image and golden image with `-a`. |

`until-exit` holds the guest until the application has ended, so an application that produces a result over time is given the time to produce it. The verdict then says in `held` whether the application's own end (`exited`) or the run's budget (`deadline`) came first. An application that ends with status 0 is a success, whether it ends during the steps or before them. Any other end makes the command exit with the application's status, or with 128 plus the signal that ended it.

### Verdicts

`xmake emulate run` ends with one of:

- `pass`
- `fail(exit N)`
- `timeout`
- `crash(signal N)`: the program counter and the last frame are printed too.
- `boot-blocked(...)`: the boot stopped before the command ran, and the verdict names where: the emulator, a process that keeps crashing, SpringBoard, or the data migration.

The verdict also carries `guest_seconds` (the guest's own clock, measured by the runner), `host_seconds` (the wall-clock length of the boot), and `daemons` (how many of the firmware's LaunchDaemons registered their services, and how long that took).

### Files of a run

Each run keeps its files in the image's `run` folder:

| File | Holds |
| --- | --- |
| `verdict` | the verdict above |
| `results` | the guest's own results, written under `/private/var/revenant` |
| `emulator.log` | the emulator's log |
| `frame.png` | the last frame |
| `debug.json` | with `debug`: the registers and the images the guest had loaded |
| `app-0.png`, `app.stdout`, `app.stderr` | with `launch`: the snapshot after the screen settled, and the application's output |

A boot that never ran the command, whose reports show a daemon was killed, is explained from the CrashReporter reports the guest wrote, which are copied beside the verdict.

## firmware

`xmake firmware [-a ARCH] [-o OUTPUT] [-l LIBRARY] ACTION RELEASE`

| Action | What it does |
| --- | --- |
| `classes RELEASE` | Writes the release's Objective-C inventory as JSON under the build folder and prints its path. |
| `extract RELEASE` | With `-l`: takes one library out of the shared cache as a Mach-O of its own, to be read, not run. |

The firmware read is the `iphoneos-firmware` package the project requires for the architecture and the release: the
earliest pinned firmware of the architecture not older than the release, as `modules/revenant/apple/firmware_pins.lua`
lists them. `-a` is `armv7`, `armv7s` or `arm64`; the default is the configured architecture. The package is installed
by configuring the project, like every package; this command downloads nothing.

The emulator boots the firmware that `emulate_firmware` names, as `release+device` (for example `6.1.3+iPhone4.1`), or by
default the firmware pinned for the architecture and `apple_minimum`. A project requires each firmware under one name,
which `firmware_version_alias` in `modules/revenant/apple/firmware_pins.lua` gives: xmake merges two requirements of one
package version and keeps the last name.

## Freeing disk

No command removes packages or build output. A run of `xmake emulate` removes the root filesystem it booted, and
`xmake emulate clean` the images. The installed packages are in xmake's global folder, and the `build/` and
`.xmake/` folders of a checkout hold its build output; those are removed by hand once they are no longer wanted. The
cache folders revenant keeps are described in [the cache and package folders](store.md).

## Environment

| Variable | Read by | Meaning |
| --- | --- | --- |
| `REVENANT_CACHE` | `modules/revenant/cache.lua` | the folder of what revenant keeps outside its sources (scratch, downloads, device and emulator state); default the `.cache` of the checkout or worktree the command runs in |
| `REVENANT_STORE` | `modules/revenant/cache.lua` | an absolute folder that holds `xmake-global`, which the analysis cache reads the SDK's packages from; default the cache folder |
| `REVENANT_RELEASE` | the import check | pins the release, so weak imports the release lacks are refused |
| `REVENANT_DEVICE` | `xmake device` | the `device.NAME.env` of the whole shell |
| `REVENANT_LINK_FIRST` | `modules/revenant/apple/linking.lua`, set by a package with `package:setenv` | `1`: the package's libraries link ahead of the other libraries of an application's link line |
| `REVENANT_EMBEDDABLE` | `modules/revenant/apple/embedded.lua`, set by a package with `package:setenv` | `1`: `revenant.embed` may carry the package; any other package is refused |
| `REVENANT_METAL_TOOLCHAIN_DMG` | the `metal-toolchain` package and `xmake bazel-toolchain` | the exported Metal toolchain image that the `metal-toolchain` package unpacks |
| `REVENANT_SWIFT_MODULES` | the `swift` rule | folders of the Swift modules a package installs, set by the package with `package:setenv` |
| `REVENANT_ASSETS_EXTRACT_CACHE` | `tools/assets_extract` | where the tool builds itself |
| `XMAKE_GLOBALDIR` | `xmake` | xmake's global folder, where the installed packages are; without it xmake's own default applies |
