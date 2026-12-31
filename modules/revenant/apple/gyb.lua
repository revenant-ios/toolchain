function python()
    return "/usr/bin/python3"
end

function expand(swift_source, template, output, define, modules)
    os.vrunv(python(), {"-B", path.join(swift_source, "utils", "gyb"), "-D" .. define, "--line-directive", "", "-o", output, template},
             {envs = {PYTHONPATH = modules or ""}})
end
