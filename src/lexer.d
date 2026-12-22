module lexer;

import std.format: format;

enum TokenType {

    // arithmetic operators: + - * / ^ % //
    Plus, Minus, Star, Slash, Caret, Percent, Floor,

    // other operators: ++
    Concat,

    // logical operators: and, or, not, xor, nand, nor
    And, Or, Not, Xor, Nand, Nor, 

    // bitwise operators: and, or, not, <<, >>
    Band, Bor, Bnot, Lshft, Rshft,

    // relational operators: equal =, equal-by-reference ==, /=, >, >=, <, <=
    Equal, EqualEqual, Unequal, Gt, Gte, Lt, Lte,

    // keywords
    Defvar, Defun, Nil, Let, If, Cond,

    // built-in functions
    Print, Newline, Panic, Error, IsNil,

    // symbol delimiters
    Lparen, Rparen,

    // comments: ;
    Semicolon,

    // literals
    Integer, Float, String, True, False,

    // misc
    Identifier, EndOfFile,
}


struct Token {

    TokenType type;
    string lexeme;

    size_t line;
    size_t col;
 
    this(TokenType type, string lexeme, size_t line, size_t col) {

        this.type = type;
        this.lexeme = lexeme;
        this.line = line;
        this.col = col;
    }
}


struct Error {

    enum ErrorType { Syntax, Compilation, Runtime, }

    immutable string msg;
    immutable string line;
    immutable size_t row;
    immutable size_t col;
    immutable ErrorType type;

    this(string msg, string line, size_t row, size_t col, ErrorType type) {

        this.msg = msg;
        this.line = line;
        this.row = row;
        this.col = col;
        this.type = type;
    }

    void reportError(immutable string src) const {

        enum Color { red, cyan, magenta, yellow, reset, }

        string[Color] ansi = [

            Color.red    : "\033[31m",
            Color.cyan   : "\033[36m",
            Color.magenta: "\033[35m",
            Color.yellow : "\033[33m",
            Color.reset  : "\033[0m",
        ];

        import std.stdio: stderr;
        import std.conv: to;

        stderr.writeln('\n', this.line);

        foreach(_; 1 .. this.col) stderr.write('-');
        stderr.writeln('^');
        stderr.writeln(ansi[Color.red], src, ansi[Color.reset], ":",
                ansi[Color.magenta], this.row, ansi[Color.reset], ":",
                ansi[Color.cyan], this.col, ansi[Color.reset], ": ",
                ansi[Color.yellow], this.type, " Error: ", ansi[Color.reset],
                this.msg);
    }
}


struct Scanner {

    private immutable string src;
    private size_t pos;
    private size_t line = 1;
    private size_t col = 1;
    Token[] tokens;
    Error[] errors;

    this(string src) { this.src = src; }

    @property private bool isAtEnd() const => this.pos >= this.src.length;

    private void advance(size_t jump = 1) { this.pos += jump; this.col += jump; }

    private void advanceToNextLine() {

        if (!this.isAtEnd && this.current == '\r' && this.canPeek() && this.peek() == '\n')
            this.advance();

        this.advance();
        this.line += 1;
        this.col = 1;
    }

    private char peek(size_t lookAhead = 1) const => this.src[this.pos + lookAhead];

    private bool canPeek(size_t lookAhead = 1) const => this.pos + lookAhead < this.src.length;

    @property private char current() => this.src[this.pos];

    void tokenise() {

        import std.ascii: isWhite, isDigit, isAlpha, isAlphaNum;

        while (!this.isAtEnd) {

            const startLine = this.line;
            const startCol = this.col;

            switch (this.current) {

                case '(': this.tokens ~= Token(TokenType.Lparen, "(", startLine, startCol);  this.advance(); break;
                case ')': this.tokens ~= Token(TokenType.Rparen, ")", startLine, startCol);  this.advance(); break;

                case '+':

                    if (this.canPeek() && this.peek() == '+') {

                        this.tokens ~= Token(TokenType.Concat, "++", startLine, startCol);
                        this.advance();

                    } else this.tokens ~= Token(TokenType.Plus, "+", startLine, startCol);

                    this.advance(); break;

                case '-': this.tokens ~= Token(TokenType.Minus, "-", startLine, startCol);   this.advance(); break;
                case '*': this.tokens ~= Token(TokenType.Star, "*", startLine, startCol);    this.advance(); break;

                case '/':

                    if (this.canPeek() && this.peek() == '/') {

                        this.tokens ~= Token(TokenType.Floor, "//", startLine, startCol);
                        this.advance();

                    } else if (this.canPeek() && this.peek() == '=') {

                        this.tokens ~= Token(TokenType.Unequal, "/=", startLine, startCol);
                        this.advance();

                    } else this.tokens ~= Token(TokenType.Slash, "/", startLine, startCol);

                    this.advance(); break;

                case '^': this.tokens ~= Token(TokenType.Caret, "^", startLine, startCol);   this.advance(); break;
                case '%': this.tokens ~= Token(TokenType.Percent, "%", startLine, startCol); this.advance(); break;

                case '<':

                    if (this.canPeek() && this.peek() == '=') {

                        this.tokens ~= Token(TokenType.Lte, "<=", startLine, startCol);
                        this.advance();

                    } else if (this.canPeek() && this.peek() == '<') {

                        this.tokens ~= Token(TokenType.Lshft, "<<", startLine, startCol);
                        this.advance();

                    } else this.tokens ~= Token(TokenType.Lt, "<", startLine, startCol);

                    this.advance(); break;

                case '>':

                    if (this.canPeek() && this.peek() == '=') {

                        this.tokens ~= Token(TokenType.Gte, ">=", startLine, startCol);
                        this.advance();

                    } else if (this.canPeek() && this.peek() == '>') {

                        this.tokens ~= Token(TokenType.Rshft, ">>", startLine, startCol);
                        this.advance();

                    } else this.tokens ~= Token(TokenType.Gt, ">", startLine, startCol);

                    this.advance(); break;

                case '=':

                    if (this.canPeek() && this.peek() == '=') {

                        this.tokens ~= Token(TokenType.EqualEqual, "==", startLine, startCol);
                        this.advance();

                    } else this.tokens ~= Token(TokenType.Equal, "=", startLine, startCol);

                    this.advance(); break;

                case ';': this.skipComment(); break;

                case '\"': this.scanString(); break;

                case '#':

                    if (this.canPeek() && (this.peek() == 't' || this.peek() == 'f')) {

                        if (!this.canPeek(2) || this.peek(2).isWhite || this.peek(2) == ')') {

                            const isTrue = this.peek() == 't';

                            this.tokens ~= Token(
                                isTrue ? TokenType.True : TokenType.False,
                                isTrue ? "#t" : "#f",
                                startLine,
                                startCol
                            );

                            this.advance(2); break;
                        }
                    }

                    this.errors ~= Error(format("Illegal token `%c`", this.current), this.getLine(), startLine, startCol, Error.ErrorType.Syntax);
                    this.advance();
                    break;

                case ' ' :
                case '\t':
                case '\v':
                case '\a':
                case '\b':
                case '\f':
                    this.advance(); break;

                case '\r':
                case '\n':
                    this.advanceToNextLine(); break;

                default:

                    if (this.current.isAlpha || this.current == '_') this.scanKeywordOrIdentifier();

                    else if (this.current.isDigit || this.current == '.') this.scanNumber();

                    else {

                        this.errors ~= Error(format("Illegal token `%c`", current), this.getLine(), this.line, this.col, Error.ErrorType.Syntax);

                        this.advance();
                    }
            }
        }

        this.tokens ~= Token(TokenType.EndOfFile, "", this.line, this.col);
    }

    
    private void skipComment() {

        while (!this.isAtEnd && this.current != '\n' && this.current != '\r')
            this.advance();

        if (!this.isAtEnd)
            this.advanceToNextLine();
    }


    private string getLine() const {

        if (this.src.length == 0) return "";

        size_t left = this.pos < this.src.length ? this.pos : this.src.length - 1;
        size_t right = this.pos < this.src.length ? this.pos : this.src.length - 1;

        while (left > 0 && this.src[left - 1] != '\n' && this.src[left - 1] != '\r') left -= 1;
        while (right < this.src.length && this.src[right] != '\n' && this.src[right] != '\r') right += 1;

        return this.src[left .. right];
    }

    // Check fast using a trie

    private void scanKeywordOrIdentifier() {

        import std.ascii: isAlphaNum;

        void scanKeyword(string keyword) {

            TokenType[string] keywordToTokenType = [

                "and"    : TokenType.And,
                "band"   : TokenType.Band,
                "bnot"   : TokenType.Bnot,
                "bor"    : TokenType.Bor,
                "cond"   : TokenType.Cond,
                "defun"  : TokenType.Defun,
                "defvar" : TokenType.Defvar,
                "if"     : TokenType.If,
                "let"    : TokenType.Let,
                "nand"   : TokenType.Nand,
                "newline": TokenType.Newline,
                "nil?"   : TokenType.IsNil,
                "nil"    : TokenType.Nil,
                "nor"    : TokenType.Nor,
                "not"    : TokenType.Not,
                "or"     : TokenType.Or,
                "panic"  : TokenType.Panic,
                "print"  : TokenType.Print,
                "xor"    : TokenType.Xor,
            ];

            const startLine = this.line;
            const startCol = this.col;
            const startPos = this.pos;

            while (!this.isAtEnd && (this.current.isAlphaNum || this.current == '_' || this.current == '?'))
                this.advance();

            const lexeme = this.src[startPos .. this.pos];
            if (auto tok = lexeme in keywordToTokenType)
                this.tokens ~= Token(*tok, lexeme, startLine, startCol);

            else
                this.tokens ~= Token(TokenType.Identifier, lexeme, startLine, startCol);
        }

        void scanIdentifier() {

            const startLine = this.line;
            const startCol = this.col;

            string identifier;
            while (!this.isAtEnd && (this.current.isAlphaNum || this.current == '_' || this.current == '\?')) {

                identifier ~= this.current;
                this.advance();
            }

            this.tokens ~= Token(TokenType.Identifier, identifier, startLine, startCol);
        }

        switch (this.current) {

            case 'a': scanKeyword("and"); break;

            case 'b':

                if (this.canPeek(3)) {

                    if (this.src[this.pos .. this.pos + 4] == "band")
                        scanKeyword("band");

                    else if (this.src[this.pos .. this.pos + 4] == "bnot")
                        scanKeyword("bnot");

                    else scanIdentifier();

                } else if (this.canPeek(2) && this.src[this.pos .. this.pos + 3] == "bor") scanKeyword("bor");

                else scanIdentifier(); break;

            case 'c': scanKeyword("cond"); break;

            case 'd':

                if (this.canPeek(3) && this.src[this.pos .. this.pos + 3] == "def") {

                    switch (this.peek(3)) {

                        case 'v': scanKeyword("defvar"); break;
                        case 'u': scanKeyword("defun");  break;
                        default : scanIdentifier();      break;
                    }

                } else scanIdentifier(); break;

            case 'i': scanKeyword("if");  break;
            case 'l': scanKeyword("let"); break;

            case 'n':

                if (this.canPeek(3) && this.src[this.pos .. this.pos + 4] == "nand")
                    scanKeyword("nand");

                else if (this.canPeek(2) && this.src[this.pos .. this.pos + 3] == "nil") {

                    if (this.canPeek(3) && this.peek(3) == '?') scanKeyword("nil?");

                    else scanKeyword("nil");

                } else if (this.canPeek(2) && this.src[this.pos .. this.pos + 3] == "not")
                    scanKeyword("not");

                else if (this.canPeek(2) && this.src[this.pos .. this.pos + 3] == "nor")
                    scanKeyword("nor");

                else if (this.canPeek() && this.peek() == 'e') scanKeyword("newline");

                else scanIdentifier(); break;

            case 'o': scanKeyword("or"); break;

            case 'p':

                if (this.canPeek()) {

                    switch (this.peek()) {

                        case 'a': scanKeyword("panic"); break;
                        case 'r': scanKeyword("print"); break;
                        default : scanIdentifier(); break;
                    }

                } else scanIdentifier(); break;

            case 'x': scanKeyword("xor"); break;

            default: scanIdentifier(); break;
        }
    }


    private void scanString() {

        const startLine = this.line;
        const startCol = this.col;
        string lexeme;
        bool closed = false;

        this.advance();

        while (!this.isAtEnd) {

            const c = this.current;

            if (c == '\"') {

                closed = true;
                this.advance();

                break;
            }

            if (c == '\n' || c == '\r') {

                this.advanceToNextLine();
                continue;
            }

            if (c == '\\') {

                if (!this.canPeek()) break;

                const esc = this.peek();
                switch (esc) {

                    case 'a', 'b', 'f', 'n', 'r', 't', 'v', '?', '\\', '\'', '\"':

                        lexeme ~= '\\';
                        lexeme ~= esc;

                        this.advance(2);
                        break;

                    default:

                        this.errors ~= Error(format("Illegal escaped character `\\%c`", esc), this.getLine(), startLine, startCol, Error.ErrorType.Syntax);
                        this.advance(2);
                        break;

                } continue;
            }

            lexeme ~= c;
            this.advance();
        }

        if (!closed)
            this.errors ~= Error("Unterminated string literal", this.getLine(), this.line, this.col, Error.ErrorType.Syntax);

        else
            this.tokens ~= Token(TokenType.String, lexeme, this.line, this.col);
    }


    private void scanNumber() {

        void syncScanner() {

            import std.ascii: isWhite;

            while (!this.isAtEnd && !this.current.isWhite && this.current != '(' && this.current != ')')
                this.advance();
        }

        import std.ascii: isDigit, isWhite;
        import std.conv: to;

        void scanBase(int base, size_t prefixLen) {

            bool isValidDigit(char c) {

                switch (base) {

                    case 2:  return '0' == c || c == '1';
                    case 8:  return '0' <= c && c <= '7';
                    case 16: return c.isDigit || ('a' <= c && c <= 'f') || ('A' <= c && c <= 'F');
                    default: return false;
                }
            }

            this.advance(prefixLen);
            const startLine = this.line;
            const startCol = this.col;
            const startPos = this.pos;

            while (!this.isAtEnd && isValidDigit(this.current))
                this.advance();

            const digits = this.src[startPos .. this.pos];

            if (base != 8 && digits.length == 0) {

                this.errors ~= Error("Missing digits in numeric literal", this.getLine(), startLine, startCol, Error.ErrorType.Syntax);

                syncScanner();
                return;
            }

            if (!this.isAtEnd && !this.current.isWhite && this.current != '(' && this.current != ')') {

                this.errors ~= Error(format("Illegal token `%c`", this.current), this.getLine(), this.line, this.col, Error.ErrorType.Syntax);

                syncScanner();
                return;
            }

            const toParse = (base == 8 && digits.length == 0) ? "0" : digits;
            const value = toParse.to!long(base).to!string;
            this.tokens ~= Token(TokenType.Integer, value, startLine, startCol);
        }

        const startLine = this.line;
        const startCol = this.col;

        if (this.current == '0' && this.canPeek()) {

            const next = this.peek();

            if (next == 'b' || next == 'B') {

                scanBase(2, 2);
                return;

            }

            if (next == 'x' || next == 'X') {

                scanBase(16, 2);
                return;
            }

            if (next.isDigit) {

                size_t lookAhead = 1;
                while (this.canPeek(lookAhead) && this.src[this.pos + lookAhead] .isDigit)
                    lookAhead += 1;

                if (this.canPeek(lookAhead)
                     && (this.src[this.pos + lookAhead] == '.'
                     || this.src[this.pos + lookAhead] == 'e'
                     || this.src[this.pos + lookAhead] == 'E')) {
                
                } else {

                    scanBase(8, 1);
                    return;
                }
            }
        }

        const startPos = this.pos;
        bool isFloat = false;

        while (!this.isAtEnd && this.current.isDigit)
            this.advance();

        if (!this.isAtEnd && this.current == '.') {

            isFloat = true;
            this.advance();

            while (!this.isAtEnd && this.current.isDigit)
                this.advance();
        }

        if (!this.isAtEnd && (this.current == 'e' || this.current == 'E')) {

            isFloat = true;
            this.advance();

            if (!this.isAtEnd && (this.current == '+' || this.current == '-'))
                this.advance();

            if (this.isAtEnd || !this.current.isDigit) {

                this.errors ~= Error("Illegal exponent in floating point literal", this.getLine(), startLine, startCol, Error.ErrorType.Syntax);

                syncScanner();
                return;
            }

            while (!this.isAtEnd && this.current.isDigit)
                this.advance();
        }

        const raw = this.src[startPos .. this.pos];

        if (raw == ".") {

            this.errors ~= Error("Illegal token `.`", this.getLine(), startLine, startCol, Error.ErrorType.Syntax);
            return;
        }

        if (!this.isAtEnd && !this.current.isWhite && this.current != '(' && this.current != ')') {

            this.errors ~= Error(format("Illegal token `%c`", this.current), this.getLine(), this.line, this.col, Error.ErrorType.Syntax);

            syncScanner();
            return;
        }

        if (isFloat) {

            const normal = raw[0] == '.' ? "0" ~ raw : raw;
            this.tokens ~= Token(TokenType.Float, normal.to!double.to!string, startLine, startCol);

        } else
            this.tokens ~= Token(TokenType.Integer, raw, startLine, startCol);
    }
}












