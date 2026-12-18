import std.stdio: stderr, writeln;
import core.stdc.stdlib: exit;

enum dCompiler = "ldc2";
enum exitFailure = 1;
enum exitSuccess = 0;



void main(string[] args) {

    goRebuildYourself(args);

    if (!cmd([dCompiler, "main.d"])) exit(exitFailure);
    if (!cmd(["./main"])) exit(exitFailure);
}


bool needsRebuild(string outputPath, string srcPath) {

    import std.file: timeLastModified;
    return timeLastModified(srcPath) > timeLastModified(outputPath);
}


void goRebuildYourself(string[] args, string src = __FILE__) {

    string bin = args[0];
    if (!needsRebuild(bin, src)) return;

    string newName = bin ~ ".old";
    stderr.writeln("RENAME: ", bin, " => ", newName);

    import std.file: rename, remove;
    rename(bin, newName);

    if (!cmd([dCompiler, src])) {

        stderr.writeln("RENAME: ", newName, " => ", bin);
        rename(newName, bin);
        exit(exitFailure);
    }

    stderr.writeln("REMOVE: ", newName);
    remove(newName);

    if (!cmd([bin])) exit(exitFailure);
    exit(exitSuccess);
}


bool cmd(scope const(char[])[] args) {

    stderr.writeln("CMD: ", args);

    import std.process: spawnProcess, wait;
    return wait(spawnProcess(args)) == 0;
}





