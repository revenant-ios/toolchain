import("fixtures")

local REFERENCE = [[
	.syntax unified
	.section __TEXT,__text,regular,pure_instructions
	.thumb
	.thumb_func
_target_fn:
	bx lr
	.section __TEXT,__swift5_typeref,regular,no_dead_strip
pair_lbl:
	.byte 0
field_lbl:
	.long _target_fn - pair_lbl - 1
]]

local CONTROL = [[
	.syntax unified
	.section __TEXT,__text,regular,pure_instructions
	.thumb
	.thumb_func
_target_fn:
	bx lr
	.section __TEXT,__swift5_typeref,regular,no_dead_strip
pair_lbl:
	.byte 0, 0
field_lbl:
	.long _target_fn - pair_lbl - 2
]]

local HIDDEN = REFERENCE:gsub("_target_fn:", "\t.private_extern _target_fn\n_target_fn:")

local CODE = [[
	.syntax unified
	.section __TEXT,__text,regular,pure_instructions
	.thumb
	.thumb_func _lookup
_lookup:
	ldr.n r0, Lliteral
LPC0:
	add r0, pc
	bx lr
	.p2align 2
Lliteral:
	.long _target_fn-(LPC0+4)
	.private_extern _target_fn
	.globl _target_fn
	.weak_definition _target_fn
	.thumb_func _target_fn
_target_fn:
	bx lr
	.subsections_via_symbols
]]

local function section_address(folder, binary, segment, section)
    local listing = fixtures.run(folder, "xcrun", {"otool", "-l", binary})
    for block in (listing .. "Section"):gmatch("(.-)Section") do
        if block:match("sectname%s+" .. section .. "%s") and block:match("segname%s+" .. segment .. "%s") then
            return tonumber(block:match("addr%s+0x(%x+)"), 16)
        end
    end
    raise("%s has no %s,%s", binary, segment, section)
end

local function reference_failures(folder, ld64, name, source, reference)
    io.writefile(path.join(folder, name .. ".s"), source)
    local library = fixtures.link(folder, ld64, "lib" .. name .. ".dylib", "armv7-apple-ios6.0", name .. ".s", {"-dynamiclib"})
    local listing = fixtures.run(folder, "xcrun", {"nm", "-arch", "armv7", "-m", library})
    local target = listing:match("(%x+)%s+%(__TEXT,__text%)[^\n]*%[Thumb%]%s+_target_fn")
    if not target then
        return {string.format("%s: _target_fn is not a Thumb function in the linked image: %s", name, listing)}
    end
    target = tonumber(target, 16)
    local field_offset = fixtures.section_offset(folder, library, "__TEXT", reference.section) + reference.field
    local base = section_address(folder, library, "__TEXT", reference.section) + reference.base
    local decoded = (base + fixtures.slot(library, field_offset)) & 0xffffffff
    local expected = target | 1
    if decoded ~= expected then
        return {string.format("%s: the reference from %#x decodes to %#x, expected %#x (the Thumb function _target_fn at %#x with bit 0 set)",
                              name, base, decoded, expected, target)}
    end
    return {}
end

function failures(opt)
    local folder = fixtures.scratch()
    io.writefile(path.join(folder, "libSystem.tbd"), fixtures.system_stub())
    local found = {}
    table.join2(found, reference_failures(folder, opt.ld64, "pair_before_field", REFERENCE, {section = "__swift5_typeref", field = 1, base = 1}))
    table.join2(found, reference_failures(folder, opt.ld64, "hidden_target", HIDDEN, {section = "__swift5_typeref", field = 1, base = 1}))
    table.join2(found, reference_failures(folder, opt.ld64, "code_literal", CODE, {section = "__text", field = 8, base = 6}))
    table.join2(found, reference_failures(folder, opt.ld64, "pair_two_before_field", CONTROL, {section = "__swift5_typeref", field = 2, base = 2}))
    os.tryrm(folder)
    return found
end
