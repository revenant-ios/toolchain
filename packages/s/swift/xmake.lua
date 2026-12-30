package("swift")
    set_kind("toolchain")
    set_homepage("https://github.com/revenant-ios/swift")
    set_description("The Swift compiler of a release, built from the patched branch of revenant-ios/swift with the changes an iOS older than the compiler's own minimum needs: the frontend takes a Swift runtime the program carries, the driver stops refusing those releases, and availability is checked against -availability-target-version; with the sources the runtime is built from, the regular expression sources and the legacy type layouts of the armv7 runtime")
    set_license("Apache-2.0 WITH Swift-exception")

    add_urls("https://github.com/revenant-ios/swift/releases/download/swift-6.4.0-RELEASE-e297bba-macos-arm64/swift-6.4.0-RELEASE-e297bba-macos-arm64.tar.xz")
    add_versions("6.4.0", "15f42a556795fc9903241370239f4b0e364dbc22cee8a93af9a077649dfa9b84")

    on_install("@macosx|arm64", function (package)
        os.vcp("*", package:installdir(), {symlink = true})
    end)

    on_test(function (package)
        local version = os.iorunv(path.join(package:installdir("bin"), "swiftc"), {"--version"})
        local release = "swift-" .. package:version():major() .. "." .. package:version():minor() .. "-RELEASE"
        assert(version:find(release, 1, true), "swiftc of the swift package reports " .. version)
        local source = package:installdir("share", "swift-source")
        assert(os.isfile(path.join(source, "stdlib", "public", "core", "CMakeLists.txt")))
        for _, architecture in ipairs({"armv7", "armv7s", "arm64", "arm64e"}) do
            assert(os.isfile(path.join(source, "stdlib", "toolchain", "legacy_layouts", "iphoneos", "layouts-" .. architecture .. ".yaml")),
                   "the swift package has no legacy type layouts for " .. architecture)
        end
        assert(os.isdir(path.join(package:installdir("share", "swift-experimental-string-processing", "Sources"), "_RegexParser")),
               "the regular expression sources are not beside the release's, and a runtime built from these would have no Regex")

        local folder = os.tmpfile() .. ".dir"
        os.mkdir(folder)
        local swiftc = path.join(package:installdir("bin"), "swiftc")
        local transcript = path.join(folder, "transcript.txt")
        local function run(argv)
            local status = os.execv(swiftc, argv, {stdout = transcript, stderr = transcript, try = true})
            return status == 0, io.readfile(transcript)
        end

        io.writefile(path.join(folder, "generic.swift"),
                     "public struct Int { public var _value: Builtin.Word }\npublic struct Held<let count: Int> { public var value: Int }\n")
        local frontend = path.join(package:installdir("bin"), "swift-frontend")
        local argv = {"-frontend", "-typecheck", "-parse-stdlib", "-module-name", "Swift", "-target", "armv7-apple-ios6.0",
                      path.join(folder, "generic.swift")}
        local refused = os.execv(frontend, argv, {stdout = transcript, stderr = transcript, try = true}) ~= 0
        assert(refused, "the frontend must refuse a feature of this Swift release at iOS 6.0 without -current-swift-runtime")
        os.vrunv(frontend, table.join(argv, {"-current-swift-runtime"}))

        io.writefile(path.join(folder, "Display.swift"),
                     "@available(iOS 13, *)\npublic func displayApi() {}\n@available(iOS 17, *)\npublic func newerApi() {}\n")
        io.writefile(path.join(folder, "client.swift"), "import Display\nfunc use() { displayApi(); newerApi() }\n")
        local ok, text = run({"-parse-stdlib", "-target", "armv7-apple-ios6.0", "-emit-module", "-module-name", "Display",
                              "-emit-module-path", path.join(folder, "Display.swiftmodule"), path.join(folder, "Display.swift")})
        assert(ok, "the module Display did not emit: " .. text)
        local client = {"-parse-stdlib", "-target", "armv7-apple-ios6.0", "-typecheck", "-module-name", "Client", "-I", folder,
                        path.join(folder, "client.swift")}
        ok, text = run(client)
        assert(not ok and text:find("only available in iOS 13", 1, true) and text:find("only available in iOS 17", 1, true),
               "without -availability-target-version the iOS 13 and iOS 17 declarations must be refused at iOS 6.0: " .. text)
        ok, text = run(table.join({"-availability-target-version", "17.0"}, client))
        assert(ok, "the iOS 13 and iOS 17 declarations must typecheck at iOS 6.0 with -availability-target-version 17.0: " .. text)

        ok, text = run(table.join({"-###", "-availability-target-version", "17.0"}, client))
        assert(ok and text:find("-availability-target-version 17.0", 1, true),
               "the driver must forward -availability-target-version to the frontend: " .. text)
        io.writefile(path.join(folder, "Resilient.swift"), "public struct Dated { var seconds: Builtin.Int64 }\n")
        io.writefile(path.join(folder, "holder.swift"), "import Resilient\nprecedencegroup AssignmentPrecedence { assignment: true }\n"
                     .. "public final class Holder { var date: Dated; init(date: __owned Dated) { self.date = date } }\n")
        io.writefile(path.join(folder, "layouts.yaml"), "Name:            Resilient\nDecls:\n  - Name:            9Resilient5DatedV\n"
                     .. "    Size:            8\n    Alignment:       8\n    ExtraInhabitants: 0\n")
        local common = {"-frontend", "-target", "armv7-apple-ios6.0", "-parse-stdlib", "-current-swift-runtime"}
        os.vrunv(frontend, table.join(common, {"-enable-library-evolution", "-emit-module", "-module-name", "Resilient", "-emit-module-path",
                                               path.join(folder, "Resilient.swiftmodule"), path.join(folder, "Resilient.swift")}))
        local lowered = os.iorunv(frontend, table.join(common, {"-enable-objc-interop", "-read-legacy-type-info-path=" .. path.join(folder, "layouts.yaml"),
                                                                "-I", folder, "-emit-ir", "-module-name", "Client", path.join(folder, "holder.swift")}))
        assert(lowered:find("@_DATA__TtC6Client6Holder = [^\n]*{ i32 %d+, i32 8, i32 16,"),
               "at iOS 6.0 a class with a field of a resilient type must carry its size, because the Objective-C runtime of that release does not compute it")
        os.tryrm(folder)
    end)
