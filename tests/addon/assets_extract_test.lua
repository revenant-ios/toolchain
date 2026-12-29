import("core.base.json")

local function run(tool, folder, arguments)
    local out, err = path.join(folder, "stdout.txt"), path.join(folder, "stderr.txt")
    local code = os.execv(tool, arguments, {try = true, stdout = out, stderr = err})
    return code, io.readfile(out) or "", io.readfile(err) or ""
end

local function plist(file)
    return json.decode(os.iorunv("plutil", {"-convert", "json", "-o", "-", file}))
end

local function extraction(tool, folder, catalogue, check)
    local output = path.join(folder, "extracted")
    local code, out = run(tool, folder, {catalogue, output})
    check(code == 0 and out:find(" images of ", 1, true) ~= nil, "a catalogue is extracted")
    local listing = json.decode(os.iorunv("assetutil", {"--info", catalogue}))
    local index = plist(path.join(output, "AssetCatalogImages.plist"))
    local count = 0
    for _ in pairs(index) do
        count = count + 1
    end
    local icons = plist(path.join(output, "AssetCatalogIcons.plist"))
    local missing, seen = {}, {}
    for position, row in ipairs(listing) do
        if position > 1 and row.AssetType == "Image" and not row.Name:startswith("ZZZZ") and index[row.Name] == nil and icons[row.Name] == nil
            and not seen[row.Name] then
            seen[row.Name] = true
            table.insert(missing, row.Name)
        end
    end
    table.sort(missing)
    check(#missing == 0, "every image the catalogue names is extracted: " .. table.concat(missing, " ", 1, math.min(#missing, 5)))
    local packed = false
    for _, entry in ipairs(os.filedirs(path.join(output, "**"))) do
        packed = packed or path.filename(entry):find("ZZZZPackedAsset", 1, true) ~= nil
    end
    check(not packed, "no atlas comes out as an image")
    local first, all_there, kinds = nil, true, true
    local scales = {[1] = true, [2] = true, [3] = true}
    local idioms = {universal = true, phone = true, pad = true}
    local images = path.join(output, "AssetCatalogImages.plist")
    local order = {}
    for name in io.readfile(images):gmatch("\n\t<key>([^<]*)</key>") do
        table.insert(order, name)
    end
    check(#order == count, string.format("the image plist names %d images at its top level, and %d were read in its order", count, #order))
    for _, name in ipairs(order) do
        for _, variant in ipairs(index[name] or {}) do
            first = first or variant
            all_there = all_there and os.isfile(path.join(output, variant.file))
            kinds = kinds and scales[variant.scale] == true and idioms[variant.idiom] == true
        end
    end
    check(first ~= nil and all_there, "every file the plist names is there")
    if first then
        local sizes = os.iorunv("sips", {"-g", "pixelWidth", "-g", "pixelHeight", path.join(output, first.file)})
        check(sizes:find(string.format("%d", first.width), 1, true) ~= nil and sizes:find(string.format("%d", first.height), 1, true) ~= nil,
              "the plist gives the pixel size of the file")
    end
    check(kinds, "only the scales and idioms of iOS 6 and the later ones asked for")
end

local function minimal_pdf(width, height, rect, color)
    local parts = {
        "%PDF-1.4\n",
        "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n",
        "2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n",
        string.format("3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %d %d] /Contents 4 0 R >>\nendobj\n", width, height)
    }
    local stream = string.format("%s rg\n%s re f\n", color, rect)
    table.insert(parts, string.format("4 0 obj\n<< /Length %d >>\nstream\n%sendstream\nendobj\n", #stream, stream))
    local offsets, pos = {}, 0
    for index, part in ipairs(parts) do
        offsets[index] = pos
        pos = pos + #part
    end
    local xref_offset = pos
    local xref = "xref\n0 5\n0000000000 65535 f \n"
    for index = 2, 5 do
        xref = xref .. string.format("%010d 00000 n \n", offsets[index])
    end
    local trailer = string.format("trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n", xref_offset)
    return table.concat(parts) .. xref .. trailer
end

local function pdf_fill_test(tool, folder, check)
    local developer = "/Applications/Xcode.app/Contents/Developer"
    local actool = path.join(developer, "usr", "bin", "actool")
    if not os.isfile(actool) then
        print("assets_extract_test: skipped the PDF fill check, actool needs a full Xcode install")
        return
    end
    local catalog = path.join(folder, "Fill.xcassets")
    local dataset = path.join(catalog, "FillTest.dataset")
    os.mkdir(dataset)
    io.writefile(path.join(catalog, "Contents.json"), [[{"info": {"author": "xcode", "version": 1}}]])
    io.writefile(path.join(dataset, "Contents.json"),
                 [[{"data": [{"filename": "fill.pdf", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}]])
    io.writefile(path.join(dataset, "fill.pdf"), minimal_pdf(20, 10, "0 0 20 10", "1 0 0"))
    local compiled = path.join(folder, "fill-compiled")
    os.mkdir(compiled)
    local code = os.execv(actool, {"--compile", compiled, "--platform", "iphoneos", "--minimum-deployment-target", "12.0",
                                    "--output-partial-info-plist", path.join(compiled, "partial.plist"), catalog},
                           {try = true, envs = {DEVELOPER_DIR = developer}})
    local catalogue = path.join(compiled, "Assets.car")
    check(code == 0 and os.isfile(catalogue), "the PDF fixture catalogue compiles")
    if code ~= 0 or not os.isfile(catalogue) then
        return
    end
    local output = path.join(folder, "fill-extracted")
    local extract_code = run(tool, folder, {catalogue, output})
    local images_plist = path.join(output, "AssetCatalogImages.plist")
    check(extract_code == 0 and os.isfile(images_plist), "the PDF fixture catalogue is extracted")
    if extract_code ~= 0 or not os.isfile(images_plist) then
        return
    end
    local index = plist(images_plist)
    local variants = index["FillTest"] or {}
    local by_scale = {}
    for _, variant in ipairs(variants) do
        by_scale[variant.scale] = variant
    end
    local sdk = os.iorunv("xcrun", {"--show-sdk-path"}):trim()
    local pixels = path.join(folder, "pixels")
    os.execv("xcrun", {"clang", "-isysroot", sdk, "-fobjc-arc", "-framework", "Foundation", "-framework", "CoreGraphics",
                       "-framework", "ImageIO", path.join(os.scriptdir(), "..", "data", "asset_catalog", "pixels.m"), "-o", pixels})
    for _, scale in ipairs({1, 2}) do
        local variant = by_scale[scale]
        check(variant ~= nil, string.format("the PDF fixture is extracted at %dx", scale))
        if variant then
            check(variant.width == 20 * scale and variant.height == 10 * scale,
                  string.format("the %dx PDF fills a canvas of %dx%d, not %dx%d", scale, 20 * scale, 10 * scale, variant.width, variant.height))
            local out, err = os.iorunv(pixels, {path.join(output, variant.file), "0.02,0.1", "0.98,0.1", "0.02,0.9", "0.98,0.9", "0.5,0.5"})
            local opaque = true
            for alpha in out:gmatch("%d+ %d+ %d+ (%d+)\n") do
                opaque = opaque and tonumber(alpha) == 255
            end
            check(opaque, string.format("the %dx PDF drawing reaches every corner and edge of its canvas", scale))
        end
    end
end

function failures(opt)
    local found = {}
    if not is_host("macosx") or not os.isdir("/System/Library/PrivateFrameworks/CoreUI.framework") then
        print("assets_extract_test: skipped, assets-extract needs a Mac with CoreUI")
        return found
    end
    local function check(condition, name)
        if not condition then
            table.insert(found, name)
        end
    end
    local revenant = path.directory(path.directory(path.absolute(opt.modules)))
    local workspace = import("workspace", {rootdir = opt.modules, anonymous = true})
    local tool = import("assets_extract", {rootdir = path.join(revenant, "tools", "assets_extract"), anonymous = true}).tool()
    local folder = workspace.fresh("assets-extract-test")
    check(run(tool, folder, {}) == 64, "no arguments is a bad command line")
    local not_catalogue = path.join(folder, "Assets.car")
    io.writefile(not_catalogue, "not a catalogue")
    local code, _, err = run(tool, folder, {not_catalogue, path.join(folder, "out")})
    check(code == 65 and err:find("not a compiled asset catalogue", 1, true) ~= nil, "a file that is not a catalogue is refused")
    local catalogue = os.getenv("REVENANT_TEST_ASSET_CATALOGUE")
    if catalogue and catalogue ~= "" and os.isfile(catalogue) then
        extraction(tool, folder, catalogue, check)
    else
        print("assets_extract_test: skipped the extraction of a catalogue: name one in REVENANT_TEST_ASSET_CATALOGUE")
    end
    pdf_fill_test(tool, folder, check)
    os.tryrm(folder)
    return found
end
