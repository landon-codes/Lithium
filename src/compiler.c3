module lithium::compiler::unity;

import lithium::compiler;
import lithium::config;
import std::io;
import std::os::process;
import std::collections::list;
import std::collections::maybe;

fn void build_unity(Config config)
{
	@pool()
	{
		List{String} command;

		// Get the compiler command
		command.push(compiler::get_compiler_name(config.compiler));

		// Adds the output file
		command.push_all(
			compiler::get_output_file_arguments(tmem, config.configPath, config.outputName, config.compiler)
		);

		// Adds the standard
		Maybe{String[]}? standard = compiler::get_standard_arguments(tmem, config.standard, config.compiler);
		if (catch error = standard)
		{
			if (error == compiler::UNSUPPORTED_COMPILER) io::printn(
				"WARNING: tcc does not support standards.\nThe standard configuration will be ignored."
			);
		}
		else
		{
			if (standard.has_value) command.push_all(standard.value);
		}

		// Make the compiler output colors
		Maybe{String} coloredOutput = compiler::get_argument_for_colored_output(config.compiler);
		if (coloredOutput.has_value) command.push(coloredOutput.value);

		// Adds extra warnings
		if (config.extraWarnings) command.push_all(compiler::get_argument_for_extra_warnings(config.compiler));
	};
}
