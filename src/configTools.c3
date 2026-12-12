module lithium::config;

import std::io::path;
import std::collections::object;
import std::collections::maybe;
import std::collections::list;
import std::os::process;

// Sees if a terminal command exists by
// attempting to run it.
fn bool command_exists(String[] command) @local
{
	return @ok(process::run(command, SpawnOptions.INHERIT_ENV));
}

fn PathList? get_dir_files(Path directory) @local
{
	return path::ls(tmem, dir: directory, no_dirs: true, no_symlinks: true, recursive: true);
}

// Returns the C/C++ compiler that the user has.
// Returns NOT_FOUND if no compiler is found.
fn CompilerType? detect_compiler(Language projectLanguage) @private
{
	// Compiler priority is defined like the following:
	// 1. clang(++)
	// 2. gcc/++
	// 3. cl
	// 4. tcc (only for C)

	switch (projectLanguage)
	{
		case C:
			const String[] CLANG_TEST = { "clang", "--version" };
			const String[] GCC_TEST = { "gcc", "--version" };
			const String[] MSVC_TEST = { "cl", "--version" };
			const String[] TCC_TEST = { "tcc" }; // tcc does not have a `--version` flag.

			if (command_exists(CLANG_TEST))
			{
				return CLANG;
			}
			else if (command_exists(GCC_TEST))
			{
				return GCC;
			}
			else if (command_exists(MSVC_TEST))
			{
				return MSVC;
			}
			else if (command_exists(TCC_TEST))
			{
				return TCC;
			}

		case CPP:
			const String[] CLANG_TEST = { "clang++", "--version" };
			const String[] GCC_TEST = { "g++", "--version" };
			const String[] MSVC_TEST = { "cl", "--version" };

			if (command_exists(CLANG_TEST))
			{
				return CLANGPP;
			}
			else if (command_exists(GCC_TEST))
			{
				return GPP;
			}
			else if (command_exists(MSVC_TEST))
			{
				return MSVC;
			}
	}

	return NOT_FOUND~;
}

// Tries to detect the language based on the project files.
// Assumes the language based on the first file found
// valid file extension found.
fn Language? detect_language(Path[] filesInProject) @private
{
	foreach (file : filesInProject)
	{
		if (file.has_extension("c"))
		{
			return C;
		}
		else if (file.has_extension("cpp") || file.has_extension("c++"))
		{
			return CPP;
		}
	}

	// Means that the language could not be
	// detected.
	return NOT_FOUND~;
}

// Tries to detect the files used in the project.
fn Path[]? detect_files(Allocator allocator, Path projectRoot) @private
{
	PathList filesInProject = path::ls(allocator, projectRoot, no_dirs: true, no_symlinks: true, recursive: true)!;
	PathList filesFound     = { };

	Language projectLanguage;
	@pool() // Cleans the memory used by converting filesInProject to `Path[]`.
	{
		projectLanguage = detect_language(filesInProject.to_array(tmem))!;
	};

	String expectedExtension;
	switch (projectLanguage)
	{
		case C:
			expectedExtension = "c";
		case CPP:
			expectedExtension = "cpp";
	}

	foreach (file : filesInProject)
	{
		if (file.has_extension(expectedExtension)) filesFound.push(file);
	}

	return filesFound.to_array(allocator);
}

fn void? read_build_type_data(Allocator allocator, Config* self, Object* configData, Path projectRoot) @private
{
	Object*? buildType = configData.get("build type");
	if (catch error = buildType)
	{
		switch (error)
		{
			// No entry was written. So
			// resort to the default values.
			case NOT_FOUND:
				self.buildType = STANDARD;
				self.warningsError = false;
				self.extraWarnings = false;
				self.enableExtensions = true;

				Maybe{Path[]} files = { };
				files.set(detect_files(allocator, projectRoot)!);
				self.files = files;
			default:
				return error~;
		}
	}
	else
	{
		self.buildType = read_build_type(buildType);
		self.files = read_files(allocator, buildType, self.buildType, projectRoot)!;
		self.warningsError = read_warnings_error(buildType);
		self.outputName = read_output_name(buildType);
	}
}

fn BuildType read_build_type(Object* buildType) @private
{
	String? type = buildType.get_string("type");
	if (try type)
	{
		switch (type)
		{
			case "standard":
				return STANDARD;
			case "full build":
				return FULL_BUILD;
			case "unity":
				return UNITY;
			default:
				return STANDARD;
		}
	}

	return STANDARD;
}

fn Maybe{Path[]}? read_files(
	Allocator allocator,
	Object* buildType,
	BuildType compilationType,
	Path projectRoot
) @private
{
	// Files are not compatible with unity builds.
	if (compilationType == UNITY) return { };

	String? projectFiles = buildType.get_string("files");
	if (try projectFiles)
	{
		projectFiles.trim("\"");
		return { .value = (Path[])projectFiles.split(allocator, ",", skip_empty: true) };
	}

	// Nothing congigured
	return { .value = detect_files(allocator, projectRoot)! };
}

fn bool read_warnings_error(Object* buildType) @private
{
	bool? warningsError = buildType.get_bool("warning_error");
	if (try warningsError) return warningsError;

	return false;
}

fn Path read_output_name(Object* buildType) @private
{
	String? outputName = buildType.get_string("output_name");
	if (try outputName) return (Path)outputName;

	return (Path)"bin/lithium";
}

fn void? read_compilation_data(Config* self, Object* configData, Path projectRoot) @private
{
	// Reads the compilation data
	Object*? compilationData = configData.get("compilation");
	if (catch error = compilationData)
	{
		switch (error)
		{
			// The compilation section was not added,
			// meaning default values can be used.
			case NOT_FOUND:
				@pool()
				{
					Path[] projectFiles = get_dir_files(projectRoot).to_tarray()!;
					self.compiler = detect_compiler(detect_language(projectFiles)!)!;
					self.standard = { };
				};

			// An unknown error occured, so it must
			// be returned.
			default:
				return error~;
		}
	}
	else
	{
		self.compiler = read_compiler(compilationData, projectRoot)!;
	}
}

fn CompilerType? read_compiler(Object* compilationData, Path projectRoot) @private
{
	String? compiler = compilationData.get_string("compiler");
	if (try compiler)
	{
		switch (compiler)
		{
			case "gcc":
				return GCC;
			case "g++":
				return GPP;
			case "clang":
				return CLANG;
			case "clang++":
				return CLANGPP;
			case "cl":
				return MSVC;
			case "tcc":
				return TCC;
		}
	}

	// Detects compiler if none is configured
	@pool()
	{
		Path[] filesInProject = get_dir_files(projectRoot)!.to_tarray();
		return detect_compiler(detect_language(filesInProject))!;
	};
}
