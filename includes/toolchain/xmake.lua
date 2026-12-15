local root = path.directory(path.directory(os.scriptdir()))
function revenant_toolchain_root()
    return root
end
add_repositories("toolchain https://github.com/revenant-ios/toolchain.git main")
includes(path.join(root, "xmake.lua"))
