import("fixtures")

function failures(opt)
    local found = {}
    local folder = fixtures.scratch()
    local project = path.join(folder, "consumer")
    os.mkdir(project)
    io.writefile(path.join(project, "xmake.lua"), table.concat({
        'set_project("consumer")',
        'includes("' .. path.join(opt.toolchain, "includes", "toolchain") .. '")',
        'includes("' .. path.join(opt.toolchain, "includes", "apple-ios") .. '")',
        'if revenant_toolchain_root() ~= "' .. path.absolute(opt.toolchain) .. '" then os.raise("the toolchain entry names another root") end',
        'set_config("apple_minimum", "6.0")',
        'set_allowedplats("iphoneos")',
        'set_allowedarchs("iphoneos|armv7")',
        'set_defaultplat("iphoneos")',
        'set_defaultarchs("iphoneos|armv7")',
        'target("consumer")',
        '    set_kind("binary")',
        '    add_files("main.c")',
        ""}, "\n"))
    io.writefile(path.join(project, "main.c"), "int main(void) { return 0; }\n")
    local log = path.join(folder, "configure.log")
    local ran = os.execv(os.programfile(), {"f", "-P", project, "-p", "iphoneos", "-a", "armv7", "-y", "--require=n"},
                         {try = true, curdir = project, stdout = log, stderr = log, envs = fixtures.published(folder, opt.toolchain)})
    local text = io.readfile(log)
    if text:find("not found in any repository", 1, true) then
        table.insert(found, "the consumer does not find the toolchain's packages: " .. text:match("[^\n]*not found in any repository[^\n]*"))
    end
    if ran ~= 0 then
        table.insert(found, "xmake f -p iphoneos -a armv7 for a consumer with only the toolchain entries failed: " .. (text:match("error:[^\n]*") or "no error line"))
    end
    os.tryrm(folder)
    return found
end
