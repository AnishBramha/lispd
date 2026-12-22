import std.stdio: stderr;
import core.stdc.stdlib: exit;
import std.file: timeLastModified, exists, rmdirRecurse, mkdirRecurse, dirEntries, SpanMode;
import std.algorithm: canFind, map, any;
import std.array: array, replace;
import std.path: buildPath, relativePath, stripExtension, dirSeparator;

enum exitFailure = 1;
enum exitSuccess = 0;

enum dCompiler = "ldc2";
enum srcDir = "./src/";
enum buildDir = "./build/";
enum targetDir = "./target/";
enum target = targetDir ~ "lispd";
enum testDir = "./tests/";
enum testBuildDir = "./build/test/";
enum testTarget = targetDir ~ "lispd_test";


void main(string[] args) {

    auto run = false, clean = false, clear = false, test = false;

    foreach (arg; args[1 .. $]) {

        switch (arg) {

            case "run"  : run = true;   break;
            case "test" : test = true;  break;
            case "clear": clear = true; goto case "clean";
            case "clean": clean = true; break;
            default     :               break;
        }
    }

    if (clean && buildDir.exists) {

        stderr.writeln("REMOVE: ", buildDir);
        buildDir.rmdirRecurse;
    }

    if (clear && targetDir.exists) {

        stderr.writeln("REMOVE: ", targetDir);
        targetDir.rmdirRecurse;
    }

    if (clean && !run)
        exit(exitSuccess);

    goRebuildYourself(args);

    if (test) {

        runTests();
        return;
    }

    goRebuildProject();

    if (run && !sync_cmd([target])) exit(exitFailure);
}


bool needsRebuild(string outputPath, string srcPath) {

    if (!outputPath.exists) return true;

    return srcPath.timeLastModified > outputPath.timeLastModified;
}


void goRebuildYourself(string[] args, string src = __FILE__) {

    import std.file: thisExePath;

    string bin = thisExePath;
    if (!needsRebuild(bin, src)) return;

    string newName = bin ~ ".old";
    stderr.writeln("RENAME: ", bin, " => ", newName);

    import std.file: rename, remove;
    rename(bin, newName);

    if (!sync_cmd([dCompiler, src])) {

        stderr.writeln("RENAME: ", newName, " => ", bin);
        rename(newName, bin);
        exit(exitFailure);
    }

    stderr.writeln("REMOVE: ", newName);
    newName.remove;

    if (!sync_cmd([bin] ~ args[1 .. $])) exit(exitFailure);
    exit(exitSuccess);
}


bool sync_cmd(scope const(char[])[] args) {

    if (args.length == 0) return false;

    stderr.writeln("CMD: ", args);

    import std.process: spawnProcess, wait;
    return args.spawnProcess.wait == 0;
}



void goRebuildProject() {

    srcDir.mkdirRecurse;
    auto srcFiles = dirEntries(srcDir, "*.d", SpanMode.depth).map!(entry => entry.name).array;

    if (target.exists) {

        auto targetTime = target.timeLastModified;
        if (!srcFiles.any!(srcFile => srcFile.timeLastModified > targetTime)) return;
    }

    if (srcFiles.length == 0) {

        stderr.writeln("ERROR: no sources found in `", srcDir, "`");
        exit(exitFailure);
    }

    buildDir.mkdirRecurse;

    string[] objFiles;
    foreach (srcFile; srcFiles) {

        auto objName = srcFile.relativePath(srcDir).stripExtension.replace(dirSeparator, "_") ~ ".o";
        auto objFile = buildPath(buildDir, objName);
        objFiles ~= objFile;

        if (objFile.exists && srcFile.timeLastModified <= objFile.timeLastModified) continue;

        if (!sync_cmd([dCompiler, "-c", srcFile, "--of=" ~ objFile])) exit(exitFailure);
    }

    targetDir.mkdirRecurse;
    if (!sync_cmd([dCompiler] ~ objFiles ~ ["--of=" ~ target])) exit(exitFailure);
}


void runTests() {

    string[] allFiles;

    if (srcDir.exists)
        allFiles ~= dirEntries(srcDir, "*.d", SpanMode.depth).map!(e => e.name).array;

    if (testDir.exists)
        allFiles ~= dirEntries(testDir, "*.d", SpanMode.depth).map!(e => e.name).array;

    if (allFiles.length == 0) {

        stderr.writeln("ERROR: no sources found for tests");
        exit(exitFailure);
    }

    testBuildDir.mkdirRecurse;
    targetDir.mkdirRecurse;

    string[] cmd = [

        dCompiler,
        "-unittest",
        "-main",
        "-I" ~ srcDir,
        "-od=" ~ testBuildDir,
        "--of=" ~ testTarget,
    ] ~ allFiles;

    if (!sync_cmd(cmd)) exit(exitFailure);
    if (!sync_cmd([testTarget])) exit(exitFailure);
}





