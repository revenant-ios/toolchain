import("fixtures")
import("revenant.device_check")

local PLIST = [[<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>%s</string><key>CFBundleExecutable</key><string>Fixture</string></dict></plist>
]]

local LISTING = "PID\tStatus\tLabel\n1233\t-\tUIKitApplication:org.example.fixture.two[0x4fdd]\n-\t0\torg.example.fixture\n77\t-\tUIKitApplication:org.example.fixture[0xd6c]\n"

local CRASHES = "/logs/Fixture_2026-01-01-000000_phone.plist\nFixtureTwo_2026-01-01-000000_phone.plist\nFixture-2026-01-01-000000.plist\nLatestCrash-Fixture.plist\nLatestCrash-FixtureTwo.plist\n"

local function archive(folder, name, identifier, apps)
    local root = path.join(folder, name)
    for _, app in ipairs(apps) do
        io.writefile(path.join(root, "Payload", app, "Info.plist"), string.format(PLIST, identifier))
        io.writefile(path.join(root, "Payload", app, "Fixture"), "program")
    end
    local file = path.join(folder, name .. ".ipa")
    os.runv("/usr/bin/ditto", {"-c", "-k", root, file})
    return file
end

function failures(opt)
    local found = {}
    local function expect(what, got, wanted)
        if got ~= wanted then
            table.insert(found, string.format("%s: %s, and it must be %s", what, tostring(got), tostring(wanted)))
        end
    end
    local folder = fixtures.scratch()
    local app = device_check.unpacked(archive(folder, "one", "org.example.fixture", {"Fixture.app"}), path.join(folder, "out"))
    expect("the application's folder", app.name, "Fixture.app")
    expect("the bundle identifier", app.identifier, "org.example.fixture")
    expect("the executable", app.executable, "Fixture")
    for name, case in pairs({two = {"org.example.fixture", {"A.app", "B.app"}}, shell = {"org.example;reboot", {"Fixture.app"}}, spaced = {"org.example.fixture", {"Fixture; reboot.app"}}}) do
        local file = archive(folder, name, case[1], case[2])
        if not fixtures.refusal(function () device_check.unpacked(file, path.join(folder, "out-" .. name)) end) then
            table.insert(found, "the archive " .. name .. " must be refused")
        end
    end
    expect("the pid of the application", device_check.running_pid(LISTING, "org.example.fixture"), 77)
    expect("the pid of an application that does not run", device_check.running_pid(LISTING, "org.example"), nil)
    expect("the crash reports of the application", table.concat(device_check.crash_reports(CRASHES, "Fixture"), " "),
           "Fixture-2026-01-01-000000.plist Fixture_2026-01-01-000000_phone.plist LatestCrash-Fixture.plist")
    expect("the lines that are new", table.concat(device_check.added("a\nb\n", "b\nc\na\nd\n"), " "), "c d")
    return found
end
