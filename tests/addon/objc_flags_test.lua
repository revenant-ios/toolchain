import("fixtures")

local FILES = 16

function failures(opt)
    local found = {}
    local folder = fixtures.scratch()
    local project = path.join(folder, "consumer")
    os.mkdir(path.join(project, "src"))
    for index = 1, FILES do
        local entry = index == 1 and "int main(void)" or string.format("int mm_%d(void)", index)
        io.writefile(path.join(project, "src", "m" .. index .. ".m"),
            string.format("#import <Foundation/Foundation.h>\n%s { @autoreleasepool { NSLog(@\"%d\"); } return 0; }\n", entry, index))
    end
    io.writefile(path.join(project, "xmake.lua"), table.concat({
        'set_project("consumer")',
        'includes("' .. path.join(opt.toolchain, "includes", "toolchain") .. '")',
        'includes("' .. path.join(opt.toolchain, "includes", "apple-ios") .. '")',
        'set_config("apple_minimum", "6.0")',
        'set_allowedplats("iphoneos")',
        'set_allowedarchs("iphoneos|armv7")',
        'set_defaultplat("iphoneos")',
        'set_defaultarchs("iphoneos|armv7")',
        'target("consumer")',
        '    add_rules("revenant::app")',
        '    add_files("src/*.m")',
        '    add_mxflags("-fobjc-arc", "-Wall")',
        '    add_frameworks("Foundation")',
        '    add_frameworks("UIKit")',
        '    set_default(false)',
        'target_end()',
        ""}, "\n"))
    local log = path.join(folder, "build.log")
    local published = fixtures.published(folder, opt.toolchain)
    local ran = os.execv(os.programfile(), {"f", "-y", "-P", project, "-p", "iphoneos", "-a", "armv7"},
                         {try = true, curdir = project, stdout = log, stderr = log, envs = published})
    if ran ~= 0 then
        table.insert(found, "xmake f for a consumer of 16 Objective-C files failed: " .. (io.readfile(log):match("error:[^\n]*") or "no error line"))
    else
        ran = os.execv(os.programfile(), {"build", "-v", "-y", "-P", project, "consumer"},
                       {try = true, curdir = project, stdout = log, stderr = log, envs = published})
        local text = io.readfile(log)
        local compiled = 0
        for line in text:gmatch("[^\n]+") do
            if line:find("clang -c", 1, true) and line:match("src/m%d+%.m") then
                compiled = compiled + 1
                if not line:find("-target armv7-apple-ios", 1, true) or not line:find("-isysroot", 1, true) then
                    table.insert(found, "an Objective-C compile of the application has no toolchain target or sysroot: " .. line:match("src/m%d+%.m"))
                    break
                end
            end
        end
        if ran ~= 0 then
            table.insert(found, "xmake build of the consumer's Objective-C files failed: " .. (text:match("error:[^\n]*") or "no error line"))
        end
        if compiled ~= FILES then
            table.insert(found, "the build compiled " .. compiled .. " Objective-C files, not " .. FILES)
        end
    end
    os.tryrm(folder)
    return found
end
