import("fixtures")

local FIXTURES = path.join(os.scriptdir(), "..", "swift_cxx")
local ARCHITECTURES = {{"armv7", "6.0"}}

local function newest(pattern)
    local best
    for _, file in ipairs(os.files(pattern)) do
        if not best or os.mtime(file) > os.mtime(best) then
            best = file
        end
    end
    return best
end

local function installed()
    local packages = fixtures.installed_packages()
    local runtime = newest(path.join(packages, "s", "swift-runtime", "6.4.0", "*", "share", "root", "**", "libswiftCxxStdlib.dylib"))
    local libcxx = newest(path.join(packages, "l", "libcxx", "21.1.6", "*", "include", "c++", "v1", "__config"))
    return runtime and {resources = path.join(runtime:match("^(.*)/share/root/"), "lib", "swift"), libraries = path.directory(runtime)},
           libcxx and path.directory(path.directory(path.directory(path.directory(libcxx))))
end

local function build(folder, opt, swift, runtime, libcxx, fixture, architecture, deployment)
    local work = path.join(folder, fixture, architecture)
    os.mkdir(work)
    local source = path.join(FIXTURES, fixture)
    local binary = path.join(work, "probe")
    local emulated = import("apple.architectures", {rootdir = opt.modules, anonymous = true}).emulated_tls(architecture, deployment)
    local argv = table.join(swift.runtime_flags({architecture = architecture, deployment = deployment, sdk = opt.sdk,
                                                 resources = runtime.resources, module = "probe", has_main = true,
                                                 cxx_headers = path.join(libcxx, "include", "c++", "v1"), emulated_tls = emulated}),
                            {"-Xcc", "-fmodule-map-file=" .. path.join(source, "module.modulemap"),
                             "-emit-object", path.join(source, "main.swift"), "-o", binary .. ".o"})
    fixtures.run(work, path.join(opt.swift, "bin", "swiftc"), argv)
    fixtures.run(work, opt.clang, {"-target", architecture .. "-apple-ios" .. deployment, "-isysroot", opt.sdk,
                                   "-fuse-ld=" .. opt.ld64, "-mlinker-version=" .. fixtures.linker_version(opt.ld64),
                                   "-L" .. runtime.libraries, "-L" .. path.join(libcxx, "lib"),
                                   "-nostdlib++", "-lc++", "-lc++abi", binary .. ".o", "-o", binary})
    return binary
end

local function libraries(folder, binary, folders)
    local files, seen, direct = {}, {}, nil
    local pending = {binary}
    while #pending > 0 do
        local names = {}
        for library in fixtures.run(folder, "xcrun", {"otool", "-L", table.remove(pending)}):gmatch("\n%s+(%S+)") do
            local name = path.filename(library)
            table.insert(names, name)
            for _, candidate in ipairs(library:startswith("/private/var/revenant/lib/") and not seen[name] and folders or {}) do
                local file = path.join(candidate, name)
                if os.isfile(file) and not seen[name] then
                    seen[name] = true
                    table.insert(files, file)
                    table.insert(pending, file)
                end
            end
        end
        direct = direct or names
    end
    return files, direct
end

local function symbols(folder, file, flag)
    local listed = {}
    for line in fixtures.run(folder, "xcrun", {"nm", flag, file}):gmatch("[^\n]+") do
        listed[line:match("(%S+)$")] = true
    end
    return listed
end

function failures(opt, fixture, needs, tls)
    local swift = import("apple.swift", {rootdir = opt.modules, anonymous = true})
    local dyld = import("apple.dyld", {rootdir = opt.modules, anonymous = true})
    local firmware = import("apple.firmware", {rootdir = opt.modules, anonymous = true})
    local found = {}
    local runtime, libcxx = installed()
    if not runtime or not libcxx then
        table.insert(found, "swift-runtime and libcxx must be installed for iphoneos before this test runs; configure with "
                            .. "xmake f -p iphoneos -a armv7, then require revenant@swift-runtime and revenant@libcxx")
        return found
    end
    local folder = fixtures.scratch()
    local abi = path.join(libcxx, "lib", "libc++abi.1.dylib")
    for _, case in ipairs(ARCHITECTURES) do
        local architecture, deployment = case[1], case[2]
        local label = fixture .. " " .. architecture .. " iOS " .. deployment
        local errors = fixtures.refusal(function ()
            local binary = build(folder, opt, swift, runtime, libcxx, fixture, architecture, deployment)
            local version = fixtures.run(folder, "xcrun", {"otool", "-l", binary}):match("LC_VERSION_MIN_IPHONEOS.-version (%S+)")
            if version ~= deployment then
                table.insert(found, label .. ": the binary must record the release it was built for, not " .. tostring(version))
            end
            local provided, loaded = libraries(folder, binary, {runtime.libraries, path.join(libcxx, "lib")})
            for _, name in ipairs(needs) do
                if not table.contains(loaded, name) then
                    table.insert(found, label .. ": the binary must load " .. name .. ", not " .. table.concat(loaded, " "))
                end
            end
            if tls then
                local undefined = symbols(folder, binary, "-u")
                for _, symbol in ipairs(tls.emulated) do
                    if not undefined[symbol] then
                        table.insert(found, label .. ": the binary must import " .. symbol .. " for emulated TLS")
                    end
                end
                for _, symbol in ipairs(tls.native) do
                    if undefined[symbol] then
                        table.insert(found, label .. ": the binary imports " .. symbol .. ", native TLS that iOS " .. deployment .. " does not provide")
                    end
                end
                local exported = symbols(folder, abi, "-gU")
                for _, symbol in ipairs(tls.emulated) do
                    if not exported[symbol] then
                        table.insert(found, label .. ": " .. abi .. " must export " .. symbol)
                    end
                end
            end
            local cache = firmware.cache_of(architecture, deployment)
            for _, missing in ipairs((dyld.missing_imports(cache, table.join({binary}, provided)))) do
                table.insert(found, label .. ": " .. path.filename(missing[1]) .. " imports " .. missing[2] .. ", which iOS " .. deployment .. " lacks")
            end
        end)
        if errors then
            table.insert(found, label .. ": " .. errors)
        end
    end
    os.tryrm(folder)
    return found
end
