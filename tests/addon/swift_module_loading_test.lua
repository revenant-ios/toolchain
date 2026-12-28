import("fixtures")

local SOURCES = {
    CoreGraphics = [[
import Foundation
public func half(_ value: CGFloat) -> CGFloat {
    return value / 2
}
]],
    CoreText = [[
import CoreText
public func size(_ font: CTFont) -> Double {
    return Double(CTFontGetSize(font))
}
]]
}

function failures(opt)
    local resources = fixtures.swift_runtime()
    if not resources then
        return {"swift-runtime must be installed for iphoneos before this test runs; configure with "
                .. "xmake f -p iphoneos -a armv7, then require revenant@swift-runtime"}
    end
    local swift = import("apple.swift", {rootdir = opt.modules, anonymous = true})
    local folder = fixtures.scratch()
    local found = {}
    for _, name in ipairs(table.orderkeys(SOURCES)) do
        local work = path.join(folder, name)
        os.mkdir(work)
        local source = path.join(work, "source.swift")
        io.writefile(source, SOURCES[name])
        local argv = table.join(swift.runtime_flags({
            architecture = "armv7", deployment = "6.0", sdk = opt.sdk, resources = resources, module = "Probe"}),
            {"-module-cache-path", path.join(work, "cache"), "-typecheck", source})
        local refused = fixtures.refusal(function ()
            fixtures.run(work, path.join(opt.swift, "bin", "swiftc"), argv)
        end)
        if refused then
            table.insert(found, "a Swift file that uses " .. name .. " must compile against the modules of the runtime it is linked "
                                .. "with, not against the interfaces of the SDK: " .. tostring(refused):sub(1, 600))
        end
    end
    os.tryrm(folder)
    return found
end
