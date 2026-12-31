--# selene: allow(unused_variable, unscoped_variables, incorrect_standard_library_use)
rockspec_format = "3.0"
package = "dockyard.nvim"
version = "scm-1"
source = {
	url = "git+https://github.com/emrearmagan/dockyard.nvim",
}
description = {
	summary = "Interactive Docker dashboard directly in your editor",
	homepage = "https://github.com/emrearmagan/dockyard.nvim",
	license = "MIT",
}
dependencies = {
	"lua >= 5.1",
}
test_dependencies = {
	"nlua",
}
build = {
	type = "builtin",
	copy_directories = {
		"plugin",
	},
}
