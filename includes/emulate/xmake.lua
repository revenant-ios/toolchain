add_requires("toolchain@emulator", {alias = "emulator"})
add_requires("revenant@swiftshader", {alias = "swiftshader"})
add_requires("revenant@emulator-guest", {alias = "emulator-guest"})

option("emulate_firmware", {showmenu = true, description = "The iphoneos-firmware package the emulator boots, as release+device, e.g. 6.1.3+iPhone4.1 (default: the firmware pinned for the architecture and apple_minimum)."})
includes(path.join(os.scriptdir(), "..", "..", "modules", "revenant", "apple", "firmware_pins.lua"))
local emulated = emulated_firmware(get_config("emulate_firmware"), get_config("arch"), get_config("apple_minimum"))
if emulated then
    require_firmware_version(emulated)
end
