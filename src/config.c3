module lithium::config;

import std::encoding::ini;
import std::collections::maybe;
import std::collections::object;
import std::collections::list;
import std::io;
import std::io::path;

enum CompilerType : int
{
	GCC,
	GPP,

	CLANG,
	CLANGPP,

	MSVC,

	TCC
}

enum Language : int
{
	C,
	CPP
}

enum BuildType : int
{
	STANDARD,
	FULL_BUILD,
	UNITY
}

struct Config @mustinit
{
	Path configPath;
	Path outputName;
	Maybe{Path} entryPoint;
	Maybe{Path[]} files;

	CompilerType compiler;
	Maybe{String} standard;
	BuildType buildType;

	bool extraWarnings;
	bool warningsError;
	bool enableExtensions;
}

fn void? Config.init(Config* self, Allocator allocator, InStream fileStream, Path projectRoot)
{
	@pool()
	{
		Object* configData = ini::load_temp(fileStream)!;

		read_compilation_data(self, configData, projectRoot)!;
		read_build_type_data(allocator, self, configData, projectRoot)!;
	};
}
