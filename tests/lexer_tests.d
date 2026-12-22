module lexer_tests;

import std.conv : to;
import std.format : format;
import std.stdio : writeln, stderr;
import lexer;

string formatToken(const Token t)
{
    return format("%d:%d: %s: %s", t.line, t.col, t.type.to!string, t.lexeme);
}

void dumpTokens(string label, string src, bool printOutput = true)
{
    auto scanner = Scanner(src);
    scanner.tokenise();

    if (printOutput)
    {
        writeln("=== ", label, " ===");
        foreach (tok; scanner.tokens)
            writeln(formatToken(tok));

        if (scanner.errors.length > 0)
        {
            stderr.writeln("--- Errors (", scanner.errors.length, ") ---");
            foreach (err; scanner.errors)
                err.reportError();
        }
    }
}

unittest
{
    // 1. Valid subset-of-Lisp program: operators, keywords, built-ins, booleans
    {
        enum src =
`defvar x 10
defun add_one (n) (+ n 1)
if (and #t (not #f)) (print "ok") (panic "fail")`;

        auto s = Scanner(src);
        s.tokenise();

        assert(s.errors.length == 0);
        assert(s.tokens[0].type == TokenType.Defvar);
        assert(formatToken(s.tokens[0]) == "1:1: Defvar: defvar");
        assert(formatToken(s.tokens[1]) == "1:8: Identifier: x");
        assert(formatToken(s.tokens[2]) == "1:10: Integer: 10");
        assert(s.tokens[$-1].type == TokenType.EndOfFile);
        dumpTokens("Valid Lisp Program", src);
    }

    // 2. Arithmetic, concatenation, bitwise, and relational operators
    {
        enum src = `+ - * / ^ % // ++ = == /= > >= < <= << >>`;
        auto s = Scanner(src);
        s.tokenise();

        const expectedTypes = [
            TokenType.Plus, TokenType.Minus, TokenType.Star, TokenType.Slash,
            TokenType.Caret, TokenType.Percent, TokenType.Floor, TokenType.Concat,
            TokenType.Equal, TokenType.EqualEqual, TokenType.Unequal,
            TokenType.Gt, TokenType.Gte, TokenType.Lt, TokenType.Lte,
            TokenType.Lshft, TokenType.Rshft, TokenType.EndOfFile
        ];

        assert(s.errors.length == 0);
        assert(s.tokens.length == expectedTypes.length);
        foreach (i, exp; expectedTypes)
            assert(s.tokens[i].type == exp);

        dumpTokens("Operators", src);
    }

    // 3. Keywords & predicates (nil vs nil?, band/bor/bnot, nand/nor/xor)
    {
        enum src = `(let ((a nil) (b (nil? x))) (band bor bnot nand nor xor cond newline))`;
        auto s = Scanner(src);
        s.tokenise();

        assert(s.errors.length == 0);
        assert(s.tokens[5].type == TokenType.Nil);
        assert(s.tokens[10].type == TokenType.IsNil);
        dumpTokens("Keywords & Predicates", src);
    }

    // 4. Edge cases: empty input, comments, CRLF, adjacent parens, numeric bases
    {
        auto empty = Scanner("");
        empty.tokenise();
        assert(empty.tokens.length == 1);
        assert(formatToken(empty.tokens[0]) == "1:1: EndOfFile: ");

        enum edgeSrc =
`; leading comment` ~ "\r\n" ~
`(0b1010 0x1f 077 3.14 1e5 2.5e-2)` ~ "\r\n" ~
`"line1\n\t\"quoted\"\?"`;

        auto s = Scanner(edgeSrc);
        s.tokenise();

        assert(s.errors.length == 0);
        assert(s.tokens[1].type == TokenType.Integer && s.tokens[1].lexeme == "10");
        assert(s.tokens[2].type == TokenType.Integer && s.tokens[2].lexeme == "31");
        assert(s.tokens[3].type == TokenType.Integer && s.tokens[3].lexeme == "63");
        assert(s.tokens[4].type == TokenType.Float);
        assert(s.tokens[8].type == TokenType.String);
        dumpTokens("Edge Cases", edgeSrc);
    }

    // 5. Error cases: unterminated string, bad escape, illegal '#', bad numbers
    {
        // Unterminated string
        auto s1 = Scanner(`(print "unterminated)`);
        s1.tokenise();
        assert(s1.errors.length >= 1);
        dumpTokens("Error: Unterminated String", `(print "unterminated)`);

        // Illegal escape inside string
        auto s2 = Scanner(`"bad\qescape"`);
        s2.tokenise();
        assert(s2.errors.length >= 1);
        dumpTokens("Error: Bad Escape", `"bad\qescape"`);

        // Invalid boolean / hash token
        auto s3 = Scanner(`#true # #x`);
        s3.tokenise();
        assert(s3.errors.length >= 2);
        dumpTokens("Error: Hash Tokens", `#true # #x`);

        // Missing digits in bases, invalid exponent, lone dot, trailing junk
        const badNumbers = [
            "0b",
            "0x",
            "1e",
            "1e+",
            ".",
            "123abc",
            "0b102"
        ];
        foreach (num; badNumbers)
        {
            auto sn = Scanner(num);
            sn.tokenise();
            assert(sn.errors.length >= 1, "Expected error for: " ~ num);
            dumpTokens("Error: Number " ~ num, num);
        }
    }
}


