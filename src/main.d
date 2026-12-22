import src.lexer;

enum exitFailure = 1;
enum exitSuccess = 0;

void main(string[] args) {

    import std.stdio: stderr;
    import core.stdc.stdlib: exit;

    if (args.length == 1) {

        stderr.writeln("Error: REPL not yet supported");
        stderr.writeln("Usage: <path to>lispd <path to file>.lisp");
        exit(exitFailure);
    }

    import std.file: readText, exists, isDir;

    immutable srcFile = args[1];

    if (!srcFile.exists) {

        stderr.writeln("Error: Source file `", srcFile, "` does not exist.");
        exit(exitFailure);
    }

    Scanner scanner = Scanner(srcFile.readText);
    debugLexer(scanner, srcFile);
}


void debugLexer(ref Scanner scanner, immutable string src) {

    import std.stdio: writeln;

    scanner.tokenise();

    foreach (token; scanner.tokens)
        writeln(src, ":", token.line, ":", token.col, ": ", token.type, " `", token.lexeme, "`");

    if (scanner.errors.length == 0) return;

    writeln("\nErrors:");

    foreach(error; scanner.errors)
        error.reportError(src);
}





