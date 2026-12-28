import("core.project.project")

function failures(opt)
    local found = {}
    local swift
    for name, rule in pairs(project.rules()) do
        if rule:get("extensions") and (rule:script("build_file") or rule:script("build_files")) then
            if rule:namespace() then
                table.insert(found, string.format("rule %s compiles the files of an extension from inside a namespace: xmake hands a batch to its rule by the name without the namespace, so the script never runs", rule:fullname()))
            end
            if table.contains(table.wrap(rule:get("extensions")), ".swift") then
                swift = rule:fullname()
            end
        end
    end
    local public = project.rule("revenant::swift")
    if not public then
        table.insert(found, "the toolchain declares no rule revenant::swift")
    elseif not swift then
        table.insert(found, "no rule of the toolchain compiles .swift files")
    elseif swift ~= public:fullname() and not table.contains(table.wrap(public:get("deps")), swift) then
        table.insert(found, "revenant::swift does not depend on " .. swift .. ", which compiles its files")
    end
    return found
end
