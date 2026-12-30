local workspace = import("revenant.workspace", {anonymous = true})

local function attempt(name, body)
    local raised
    local returned = try {
        function ()
            return workspace.task(name, body)
        end,
        catch {
            function (errors)
                raised = tostring(errors)
            end
        }
    }
    return returned, raised
end

function failures(opt)
    local found = {}
    local function expect(condition, message)
        if not condition then
            table.insert(found, message)
        end
    end
    local shared = workspace.run()
    local folder, made, fixed
    local returned = attempt("task-scratch-test", function (given)
        folder, made, fixed = given, workspace.fresh("made"), workspace.run("fixed", "inner")
        io.writefile(path.join(made, "file"), "text")
        os.runv("chmod", {"-R", "a-w", made})
        return "the result"
    end)
    expect(returned == "the result", "a task must return what its body returns, got " .. tostring(returned))
    expect(made:startswith(folder .. "/") and fixed:startswith(folder .. "/"), "the folders a task makes must be inside its own: " .. made .. ", " .. fixed)
    expect(not os.isdir(folder), "a finished task left " .. folder)

    local halfway
    local _, raised = attempt("task-scratch-test", function ()
        halfway = workspace.fresh("halfway")
        raise("it failed halfway")
    end)
    expect(raised and raised:find("it failed halfway", 1, true), "a task must raise the error of its body, got " .. tostring(raised))
    expect(halfway and not os.isdir(halfway) and not os.isdir(folder), "a task that failed halfway left its scratch folder")

    os.mkdir(path.join(folder, "crashed"))
    attempt("task-scratch-test", function (given)
        expect(#os.filedirs(path.join(given, "*")) == 0, "a task must replace what a crashed run of it left")
    end)

    local child
    attempt("task-scratch-test", function (given)
        child = os.iorunv(os.programfile(), {"l", "-P", os.projectdir(), path.join(opt.modules, "workspace.lua"), "run", "child"}):trim()
        expect(child == path.join(given, "child"), "a program a task starts must work in the folder of the task, got " .. child)
    end)
    expect(not os.isdir(child), "a finished task left the folder of a program it started")
    expect(workspace.run() == shared, "after a task the folder must be the earlier one again")
    return found
end
