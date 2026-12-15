import("lib.detect.find_tool")
import("core.tool.toolchain")
import("fixtures")

local SOURCE = "int aes_probe(int key) { return key * 3 + 1; }\n"

local SCRIPT = [[#!/bin/sh
if [ "$1" = "--version" ]; then
    cat "$(dirname "$0")/identity"
    exit 0
fi
exec %s "$@"
]]

local function compiler(folder, real, identity)
    os.mkdir(folder)
    io.writefile(path.join(folder, "clang"), SCRIPT:format(real))
    os.runv("chmod", {"+x", path.join(folder, "clang")})
    io.writefile(path.join(folder, "identity"), identity .. "\n")
    return path.join(folder, "clang")
end

local function stats(ccache, cache)
    local out = os.iorunv(ccache, {"--print-stats"}, {envs = {CCACHE_DIR = cache}})
    local values = {}
    for key, value in out:gmatch("(%S+)%s+(%d+)") do
        values[key] = tonumber(value)
    end
    return values
end

local function hits(values)
    return values.direct_cache_hit + values.preprocessed_cache_hit
end

local function compile(ccache, cache, folder, clang, check)
    local before = hits(stats(ccache, cache))
    os.iorunv(ccache, {clang, "-c", "aes.c", "-o", clang .. ".o"}, {curdir = folder,
        envs = {CCACHE_DIR = cache, CCACHE_COMPILERCHECK = check}})
    return hits(stats(ccache, cache)) > before
end

function failures(opt)
    local found = {}
    local tool = find_tool("ccache")
    if not tool then
        return {"ccache is not installed, so the compiler identity cannot be tested: brew install ccache"}
    end
    local ccache = tool.program
    local identity = import("apple.ccache", {rootdir = opt.modules, anonymous = true})
    local real = os.iorunv("xcrun", {"--find", "clang"}):trim()
    local folder = fixtures.scratch()
    io.writefile(path.join(folder, "aes.c"), SOURCE)
    local first = compiler(path.join(folder, "one"), real, "clang version 21.1.6 (https://github.com/revenant-ios/llvm-project a7fdd415907615c1aa00449eb6e18ff081966037)")
    local second = compiler(path.join(folder, "two"), real, "clang version 21.1.6 (https://github.com/revenant-ios/llvm-project 75f35a88f0232049f066e7e2ba2552603b5c0fef)")

    local content = path.join(folder, "content-cache")
    compile(ccache, content, folder, first, "content")
    if not compile(ccache, content, folder, second, "content") then
        table.insert(found, "control: with compiler_check=content two installs with identical driver bytes do not share an object, so the test does not reproduce the collision")
    end

    local first_check = identity.compilercheck(first)
    local second_check = identity.compilercheck(second)
    if not first_check:startswith("string:clang version 21.1.6 (") or first_check == second_check then
        table.insert(found, "the toolchain identity is not the version line of the release, or two releases have the same one: " .. first_check .. " / " .. second_check)
    end
    local identified = path.join(folder, "identified-cache")
    compile(ccache, identified, folder, first, first_check)
    if compile(ccache, identified, folder, second, second_check) then
        table.insert(found, "two llvm installs with different versions share a ccache object once the toolchain sets " .. identity.variable())
    end

    if os.getenv(identity.variable()) then
        table.insert(found, identity.variable() .. " is set in the xmake process, so every compile of the run gets it, not only the apple-ios toolchain's")
    end
    local host = toolchain.load("clang", {plat = "macosx", arch = os.arch()})
    if not host or not host:check() then
        table.insert(found, "the host clang toolchain does not load, so the check of its environment cannot run")
    else
        host:load()
        if (host:runenvs() or {})[identity.variable()] then
            table.insert(found, "a host toolchain compile in the same xmake run gets " .. identity.variable() .. ", which is the apple-ios toolchain's identity")
        end
    end

    os.tryrm(folder)
    return found
end
