local root = path.directory(path.directory(os.scriptdir()))
function revenant_toolchain_root()
    return root
end
if revenant_toolchain_recipes ~= nil and revenant_toolchain_recipes() == "installed" then
    add_repositories("toolchain " .. root)
else
    add_repositories("toolchain https://github.com/revenant-ios/toolchain.git main")
end
includes(path.join(root, "xmake.lua"))
