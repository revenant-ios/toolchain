includes(path.join(os.scriptdir(), "..", "..", "modules", "revenant", "apple", "sdk.lua"))
local named = get_config("apple_sdk") or ""
local sdk = {name = "iphoneos-sdk", version = named ~= "" and named or apple_sdk_release()}
for _, name in ipairs({"apple-compat", "swift-crypto", "swift-embedded"}) do
    add_requireconfs(name, {configs = {apple_sdk = sdk.version}})
    add_requireconfs("**." .. name, {configs = {apple_sdk = sdk.version}})
end
local ld64 = {name = "ld64", version = "956.6.2"}
local ldid = {name = "ldid", version = "2.1.5-procursus7+23.gaf86971"}
local llvm = {name = "llvm", version = "21.1.6"}

local compat_only = get_config("apple_compat_only")
for _, tool in ipairs(compat_only and {sdk, ld64, llvm} or {sdk, ld64, ldid, llvm}) do
    add_requires("toolchain@" .. tool.name .. " " .. tool.version, {alias = tool.name, host = tool == ldid})
end

add_requireconfs("**.iphoneos-sdk", {override = true, version = sdk.version})

add_requires("toolchain@cctools-strip 1030.6.3", {alias = "strip", host = true, system = false})

add_requireconfs("**.cmake", {override = true, version = "4.5.1", system = false})
add_requireconfs("**.ninja", {override = true, version = "v1.13.2", system = false})
add_requireconfs("**.m4", {system = false})
add_requireconfs("**.pkgconf", {override = true, version = "2.5.1", system = false})

local minimum = get_config("apple_minimum")

includes(path.join(os.scriptdir(), "..", "..", "modules", "revenant", "apple", "firmware_pins.lua"))
if minimum then
    if not compat_only then
        require_firmware(get_config("arch"), slice_release(get_config("arch"), minimum))
    end
end

if minimum then
    local toolchain = string.format("revenant::apple-ios[minimum=%s,sdk=%s,ld64=%s,llvm=%s,optimize=packages]", minimum, sdk.version, ld64.version, llvm.version)
    add_requireconfs("*|" .. sdk.name .. "|" .. ld64.name .. "|" .. ldid.name .. "|" .. llvm.name .. "|firmware-tools|iphoneos-firmware|emulator|swiftshader|libplist|openssl-host|strip", {configs = {toolchains = toolchain}})
end
