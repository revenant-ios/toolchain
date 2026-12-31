import("fixtures")

local function stub(sdk, install, folder, class)
    io.writefile(path.join(sdk, folder, path.basename(install) .. ".tbd"), table.concat({
        "--- !tapi-tbd-v3",
        "archs:                 [ armv7, arm64 ]",
        "platform:              ios",
        "install-name:          " .. install,
        "exports:",
        "  - archs:                [ armv7, arm64 ]",
        "    objc-classes:         [ " .. class .. " ]",
        "...",
        ""
    }, "\n"))
end

function failures(arguments)
    local dyld = import("apple.dyld", {rootdir = arguments.modules, anonymous = true})
    local sdk = path.join(fixtures.scratch(), "iPhoneOS.sdk")
    local frameworks = path.join("System", "Library", "Frameworks")
    local plain, held = "/System/Library/Frameworks/Plain.framework/Plain", "/System/Library/Frameworks/Held.framework/Held"
    stub(sdk, plain, path.join(frameworks, "Plain.framework"), "PlainClass")
    local cryptex = path.join("System", "Cryptexes", "OS", frameworks, "Held.framework")
    stub(sdk, held, cryptex, "HeldClass")
    os.ln(path.join("..", "..", "..", cryptex), path.join(sdk, frameworks, "Held.framework"))
    local owners = dyld.sdk_owners(sdk)
    local found = {}
    for symbol, install in pairs({["_OBJC_CLASS_$_PlainClass"] = plain, ["_OBJC_CLASS_$_HeldClass"] = held}) do
        local named = table.concat(owners[symbol] or {}, ", ")
        if named ~= install then
            table.insert(found, string.format("%s belongs to %s, and the SDK's owners name '%s'", symbol, install, named))
        end
    end
    return found
end
