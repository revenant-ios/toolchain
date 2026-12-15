import("lib.detect.find_tool")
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

local function compile(ccache, cache, folder, clang, check)
    local before = stats(ccache, cache)
    os.iorunv(ccache, {clang, "-c", "aes.c", "-o", clang .. ".o"}, {curdir = folder,
        envs = {CCACHE_DIR = cache, CCACHE_COMPILERCHECK = check}})
    local after = stats(ccache, cache)
    local hits = (after.direct_cache_hit + after.preprocessed_cache_hit) - (before.direct_cache_hit + before.preprocessed_cache_hit)
    return hits > 0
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

    local identified = path.join(folder, "identified-cache")
    compile(ccache, identified, folder, first, identity.compilercheck())
    if compile(ccache, identified, folder, second, identity.compilercheck()) then
        table.insert(found, "two llvm installs with different versions share a ccache object once the toolchain sets " .. identity.variable())
    end

    os.tryrm(folder)
    return found
end
