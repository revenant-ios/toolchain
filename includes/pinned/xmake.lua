local root = path.directory(path.directory(os.scriptdir()))
function revenant_toolchain_root()
    return root
end
add_repositories("toolchain " .. root)
includes(path.join(root, "xmake.lua"))
