import("fixtures")

local HEADER = [[
static inline int *counter(void) {
    static _Thread_local int value;
    return &value;
}
]]

function failures(opt)
    local folder = fixtures.scratch()
    local found = {}
    io.writefile(path.join(folder, "counter.h"), HEADER)
    io.writefile(path.join(folder, "module.modulemap"), "module Counter { header \"counter.h\" }\n")
    io.writefile(path.join(folder, "main.swift"), "import Counter\n")
    local log = path.join(folder, "log")
    local ran = os.execv(path.join(opt.swift, "bin", "swiftc"),
                         {"-explicit-module-build", "-disable-clang-target", "-module-cache-path", path.join(folder, "modules"), "-parse-stdlib",
                          "-parse-as-library", "-target", "armv7-apple-ios6.0", "-sdk", opt.sdk, "-Xcc", "-femulated-tls", "-I", folder,
                          "-module-name", "Main", "-v", "-c", path.join(folder, "main.swift"), "-o", path.join(folder, "main.o")},
                         {try = true, stdout = log, stderr = log})
    local text = io.readfile(log) or ""
    if ran ~= 0 then
        return {"a module that declares a thread_local must build explicitly for iOS 6: " .. (text:match("[^\n]*error:[^\n]*") or text)}
    end
    local jobs = 0
    for line in text:gmatch("[^\n]+") do
        if line:find("-emit-pcm", 1, true) then
            jobs = jobs + 1
            if not line:find("-femulated-tls", 1, true) then
                table.insert(found, "a job that builds a module lacks -femulated-tls: " .. line:sub(1, 300))
            end
        end
    end
    if jobs == 0 then
        table.insert(found, "the build made no module of its own")
    end
    return found
end
