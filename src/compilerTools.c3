module lithium::compiler;

excuse UNSUPPORTED_COMPILER;

import lithium::config;
import std::io::path;
import std::collections::maybe;

fn Path get_output_file(Allocator allocator, Path configPath, Path outputName) @feat(POSIX)
{
	Path projectRoot = configPath.parent()!!;
	return (Path)string::format(allocator, "%s/%s", projectRoot, outputName);
}

fn Path get_output_file(Allocator allocator, Path configPath, Path outputName) @feat(WIN32)
{
	Path projectRoot = configPath.parent()!!;
	return (Path)string::format(allocator, "%s\\%s.exe", projectRoot, outputName);
}

fn String[] get_output_file_arguments(Allocator allocator, Path configPath, Path outputName, CompilerType compiler)
{
	Path outputFile = get_output_file(allocator, configPath, outputName);

	switch
	{
		case compiler == CLANG || compiler == CLANGPP || compiler == GCC || compiler == GPP || compiler == TCC:
			return { "-o", outputFile };
		case compiler == MSVC:
			String output = string::format(allocator, "/Fe\"%s\"", outputFile);
			return { output };
	}

	// This should never be reached.
	return { };
}

fn Maybe{String[]}? get_standard_arguments(Allocator allocator, Maybe{String} standard, CompilerType compiler)
{
	if (!standard.has_value) return { };

	switch
	{
		case compiler == GCC || compiler == GPP || compiler == CLANG || compiler == CLANGPP:
			String[] argument = { string::format(allocator, "-std=%s", standard.value) };
			return { .value = argument, .has_value = true };
		case compiler == TCC:
			return UNSUPPORTED_COMPILER~;
		case compiler == MSVC:
			String[] argument = { string::format(allocator, "/std:%s", standard.value) };
			return { .value = argument, .has_value = true };
	}

	// This should never be reached.
	return { };
}

fn String get_compiler_name(CompilerType compiler)
{
	switch (compiler)
	{
		case GCC:
			return "gcc";
		case GPP:
			return "g++";
		case CLANG:
			return "clang";
		case CLANGPP:
			return "clang++";
		case MSVC:
			return "cl";
		case TCC:
			return "tcc";
	}
}

fn Maybe{String} get_argument_for_colored_output(CompilerType compiler)
{
	switch
	{
		case compiler == CLANG || compiler == CLANGPP:
			return { .value = "-color-diagnostics", .has_value = true };
		case compiler == GCC || compiler == GPP:
			return { .value = "-fdiagnostics-color=always", .has_value = true };
	}

	return { };
}

fn String[] get_argument_for_extra_warnings(CompilerType compiler)
{
	switch (compiler)
	{
		case GCC:
		case GPP:
		case CLANG:
		case CLANGPP:
			static String[*] args = { "-Wall", "-Wextra" };
			return &args;
		case TCC:
			static String[*] args = { "-Wall" };
			return &args;
		case MSVC:
			static String[*] args = { "/W4" };
			return &args;
		default:
			return { };
	}
}
