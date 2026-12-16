package syntax

import { Delimiter, Group, Ident, Literal, Punct, Spacing, Span, TokenStream, TokenTree } from "macros"

/// Something `syntax` can parse (`syn::parse::Parse`).
public trait Parse {
    func parse(input: &mut ParseBuffer) -> Result<Self>
}

/// Tokens being parsed, with a position in them (`syn`'s `ParseBuffer`,
/// which macros take as `ParseStream`). The inside of a group is parsed
/// with a buffer of its own.
@derive(Clone)
public struct ParseBuffer {
    trees: Vec<TokenTree>
    pos: uint
    /// Where errors at the end go: the group's closing delimiter.
    end: Span
}

implement ParseBuffer {
    /// A buffer over `tokens`.
    public func new(tokens: TokenStream) -> ParseBuffer {
        ParseBuffer { trees: treesOf(tokens), pos: 0, end: Span.callSite() }
    }

    /// A buffer over the inside of `group`.
    public func ofGroup(group: &Group) -> ParseBuffer {
        ParseBuffer { trees: group.trees().toVec(), pos: 0, end: group.spanClose() }
    }

    /// Parses a `T` here.
    public func parse<T: Parse>(&mut self) -> Result<T> { T.parse(self) }

    /// Whether every token has been parsed.
    public func isEmpty(&self) -> bool { self.pos >= self.trees.len() }

    /// The next token, if there's one, without taking it.
    public func peekTree(&self) -> Option<&TokenTree> { self.trees.get(self.pos) }

    /// The token `n` after the next one.
    public func peekNth(&self, n: uint) -> Option<&TokenTree> { self.trees.get(self.pos + n) }

    /// Takes the next token.
    public func next(&mut self) -> Option<TokenTree> {
        let t = self.trees.get(self.pos).cloned()
        if t.isSome() {
            self.pos += 1
        }
        t
    }

    /// The span of the next token, or of the end.
    public func span(&self) -> Span {
        match self.peekTree() {
            Some(t) => t.span()
            None => self.end
        }
    }

    /// An error at the next token.
    public func error(&self, message: &string) -> Error { Error.new(self.span(), message) }

    /// An error for an unexpected next token: "expected X, found Y".
    public func expected(&self, what: &string) -> Error {
        match self.peekTree() {
            Some(t) => Error.new(t.span(), format("expected {what}, found `{}`", describeTree(t)).asStr())
            None => Error.new(self.end, format("expected {what}").asStr())
        }
    }

    /// Fails unless every token has been parsed.
    public func expectEnd(&self) -> Result<()> {
        match self.peekTree() {
            None => Ok(())
            Some(t) => Err(Error.new(t.span(), format("unexpected `{}`", describeTree(t)).asStr()))
        }
    }

    /// Whether the next token starts a line.
    public func atLineStart(&self) -> bool {
        match self.peekTree() {
            Some(t) => t.startsLine()
            None => false
        }
    }

    /// Whether the next token starts a line that ends what came before:
    /// it starts a line, and isn't one of the tokens that continue the line
    /// before (`.`, a binary operator, `as`, `where`, `else`). From tokens,
    /// `- x` and `-x` look alike, so a line starting with `-` or `*` (as
    /// in `*p = 1`) is taken to start a new statement.
    public func atStatementEnd(&self) -> bool {
        let t = match self.peekTree() {
            Some(t) => t
            None => return true
        }
        if !t.startsLine() {
            return false
        }
        match t {
            TokenTree.Ident(i) => i.isRaw() || !["as", "where", "else"].contains(&i.name())
            TokenTree.Punct(p) => {
                let c = p.asChar()
                // `..` continues; `.5` can't start a statement anyway.
                if c == '.' {
                    return false
                }
                // `!x`, `-x`, `*x`, `@attr`, `#x`, `|x|`… start one; `!=` doesn't.
                if c == '!' {
                    return !self.peekPunct("!=")
                }
                !"+/%^&|<>=".contains(c)
            }
            _ => true
        }
    }

    /// The tokens not yet parsed, taking them.
    public func rest(&mut self) -> TokenStream {
        var out = TokenStream.new()
        while let Some(t) = self.next() {
            out.push(t)
        }
        out
    }

    /// A copy to look further ahead with (`syn`'s `fork`): parsing it moves
    /// only it. `advanceTo` catches this buffer up with it.
    public func fork(&self) -> ParseBuffer { self.clone() }

    /// Moves to where `fork` got.
    public func advanceTo(&mut self, fork: &ParseBuffer) { self.pos = fork.pos }

    // -----------------------------------------------------------------------
    // Names
    // -----------------------------------------------------------------------

    /// Whether the next token is the name or keyword `word`.
    public func peekWord(&self, word: &string) -> bool {
        match self.peekTree() {
            Some(TokenTree.Ident(i)) => !i.isRaw() && i.name() == word
            _ => false
        }
    }

    /// Whether the token `n` after the next is the name or keyword `word`.
    public func peekWordAt(&self, n: uint, word: &string) -> bool {
        match self.peekNth(n) {
            Some(TokenTree.Ident(i)) => !i.isRaw() && i.name() == word
            _ => false
        }
    }

    /// Takes the keyword `word` if it's next.
    public func eatWord(&mut self, word: &string) -> Option<Span> {
        if self.peekWord(word) {
            let span = self.span()
            self.pos += 1
            return Some(span)
        }
        None
    }

    /// Takes the keyword `word`, which must be next.
    public func expectWord(&mut self, word: &string) -> Result<Span> {
        match self.eatWord(word) {
            Some(s) => Ok(s)
            None => Err(self.expected(format("`{word}`").asStr()))
        }
    }

    /// Whether a name (not a keyword) is next.
    public func peekIdent(&self) -> bool {
        match self.peekTree() {
            Some(TokenTree.Ident(i)) => i.isRaw() || !isKeyword(i.name())
            _ => false
        }
    }

    /// Takes any name or keyword, which must be next (`Ident::parse_any`).
    public func parseAnyIdent(&mut self) -> Result<Ident> {
        match self.peekTree() {
            Some(TokenTree.Ident(i)) => {
                let i = i.clone()
                self.pos += 1
                Ok(i)
            }
            _ => Err(self.expected("a name"))
        }
    }

    // -----------------------------------------------------------------------
    // Punctuation
    // -----------------------------------------------------------------------

    /// Whether the punctuation `p` is next: one mark, or several written
    /// together, as `->` or `..=`.
    public func peekPunct(&self, p: &string) -> bool { self.punctAt(0, p) }

    /// Whether the punctuation `p` starts `n` tokens after the next one.
    public func peekPunctAt(&self, n: uint, p: &string) -> bool { self.punctAt(n, p) }

    func punctAt(&self, n: uint, p: &string) -> bool {
        let chars: Vec<char> = p.chars().collect()
        var k: uint = 0
        while k < chars.len() {
            match self.trees.get(self.pos + n + k) {
                Some(TokenTree.Punct(q)) => {
                    if q.asChar() != chars[k] {
                        return false
                    }
                    // Each mark but the last must touch the next.
                    if k + 1 < chars.len() && q.spacing() != Spacing.Joint {
                        return false
                    }
                }
                _ => return false
            }
            k += 1
        }
        true
    }

    /// Takes the punctuation `p` if it's next, giving its marks' spans.
    public func eatPunct(&mut self, p: &string) -> Option<Vec<Span>> {
        if !self.peekPunct(p) {
            return None
        }
        var spans = Vec.new()
        for _ in p.chars() {
            spans.push(self.span())
            self.pos += 1
        }
        Some(spans)
    }

    /// Takes the punctuation `p`, which must be next.
    public func expectPunct(&mut self, p: &string) -> Result<Vec<Span>> {
        match self.eatPunct(p) {
            Some(s) => Ok(s)
            None => Err(self.expected(format("`{p}`").asStr()))
        }
    }

    /// Takes a `,` or a line break between list items: whether there was
    /// either. A line break is the next token starting a line.
    public func eatSeparator(&mut self) -> bool {
        if self.eatPunct(",").isSome() || self.eatPunct(";").isSome() {
            return true
        }
        self.atLineStart()
    }

    // -----------------------------------------------------------------------
    // Groups and literals
    // -----------------------------------------------------------------------

    /// Whether a group with `delimiter` is next.
    public func peekGroup(&self, delimiter: Delimiter) -> bool {
        match self.peekTree() {
            Some(TokenTree.Group(g)) => g.delimiter() == delimiter
            _ => false
        }
    }

    /// Takes a group with `delimiter`, which must be next.
    public func expectGroup(&mut self, delimiter: Delimiter) -> Result<Group> {
        match self.peekTree() {
            Some(TokenTree.Group(g)) => {
                if g.delimiter() == delimiter {
                    let g = g.clone()
                    self.pos += 1
                    return Ok(g)
                }
            }
            _ => {}
        }
        let what = match delimiter {
            Delimiter.Parenthesis => "`(`"
            Delimiter.Brace => "`{`"
            Delimiter.Bracket => "`[`"
            Delimiter.None => "a group"
        }
        Err(self.expected(what))
    }

    /// Whether a literal is next.
    public func peekLiteral(&self) -> bool {
        match self.peekTree() {
            Some(TokenTree.Literal(_)) => true
            Some(TokenTree.Punct(p)) => {
                // A negative number.
                p.asChar() == '-' && match self.peekNth(1) {
                    Some(TokenTree.Literal(_)) => true
                    _ => false
                }
            }
            _ => false
        }
    }
}

/// The trees of `tokens`.
func treesOf(tokens: TokenStream) -> Vec<TokenTree> {
    var out = Vec.new()
    for t in tokens {
        out.push(t)
    }
    out
}

/// A token as written, for messages.
public func describeTree(t: &TokenTree) -> String {
    match t {
        TokenTree.Group(g) => match g.delimiter() {
            Delimiter.Parenthesis => "(".toString()
            Delimiter.Brace => "{".toString()
            Delimiter.Bracket => "[".toString()
            Delimiter.None => g.stream().toString()
        }
        other => other.toString()
    }
}

/// Vertex's strict and reserved keywords: names that can't be identifiers
/// without `r#`. (`from`, `raw`, `safe` and `union` are keywords only in
/// their places, and can be names.)
public func isKeyword(name: &string) -> bool {
    [
        "_", "as", "async", "await", "break", "class", "const", "continue", "dyn", "else",
        "enum", "extern", "false", "for", "func", "if", "impl", "implement", "import", "in",
        "internal", "let", "loop", "match", "mut", "package", "public", "ref", "return",
        "self", "Self", "static", "struct", "trait", "true", "type", "unsafe", "use", "var",
        "where", "while", "abstract", "become", "box", "crate", "do", "final", "fn", "gen",
        "macro", "mod", "move", "override", "priv", "pub", "super", "try", "typeof",
        "unsized", "virtual", "yield",
    ].contains(&name)
}
