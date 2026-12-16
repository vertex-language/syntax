package syntax

import { Group, Ident, Literal, Punct, Spacing, Span, ToTokens, TokenStream, TokenTree, Delimiter } from "macros"
import { FromStr } from "str"
import { Display, Formatter, Result as FmtResult } from "fmt"

// ---------------------------------------------------------------------------
// Names and lifetimes
// ---------------------------------------------------------------------------

/// A name: not a keyword, unless written `r#name`.
implement Parse for Ident {
    func parse(input: &mut ParseBuffer) -> Result<Ident> {
        if input.peekIdent() {
            return input.parseAnyIdent()
        }
        if let Some(TokenTree.Ident(i)) = input.peekTree() {
            return Err(Error.new(i.span(), format("expected a name, found keyword `{i}`").asStr()))
        }
        Err(input.expected("a name"))
    }
}

/// Whether `name` is a lifetime's: camelCase, `static` or `_`. Type names
/// are PascalCase, except the built-in ones (`int32`, `string`).
public func isLifetimeName(name: &string) -> bool {
    if name == "static" || name == "_" {
        return true
    }
    match name.chars().next() {
        Some(c) => c.isLowercase() && !isBuiltinType(name) && !isKeyword(name)
        None => false
    }
}

/// The built-in types whose names are lowercase.
public func isBuiltinType(name: &string) -> bool {
    [
        "bool", "char", "string", "str", "never", "int", "uint", "int8", "int16", "int32",
        "int64", "int128", "uint8", "uint16", "uint32", "uint64", "uint128", "float16",
        "bfloat16", "float32", "float64", "float128",
    ].contains(&name) || name.startsWith("c_")
}

/// A lifetime: `a`, `static`, `_` (Rust's `'a`).
@derive(Clone, PartialEq, Eq, Hash)
public struct Lifetime {
    public ident: Ident
}

implement Lifetime {
    public func new(name: &string, span: Span) -> Lifetime {
        Lifetime { ident: Ident.new(name, span) }
    }

    public func span(&self) -> Span { self.ident.span() }
}

implement Parse for Lifetime {
    func parse(input: &mut ParseBuffer) -> Result<Lifetime> {
        match input.peekTree() {
            Some(TokenTree.Ident(i)) => {
                if isLifetimeName(i.name()) || i.name() == "static" {
                    let ident = i.clone()
                    input.next()
                    return Ok(Lifetime { ident })
                }
            }
            _ => {}
        }
        Err(input.expected("a lifetime"))
    }
}

implement ToTokens for Lifetime {
    func toTokens(&self, tokens: &mut TokenStream) { self.ident.toTokens(tokens) }
}

implement Display for Lifetime {
    func fmt(&self, f: &mut Formatter) -> FmtResult { Display.fmt(&self.ident, f) }
}

// ---------------------------------------------------------------------------
// Literals
// ---------------------------------------------------------------------------

/// A literal (`syn::Lit`).
@derive(Clone)
public enum Lit {
    Str(LitStr)
    ByteStr(LitByteStr)
    CStr(LitCStr)
    Byte(LitByte)
    Char(LitChar)
    Int(LitInt)
    Float(LitFloat)
    Bool(LitBool)
    /// Anything else a literal token can be.
    Verbatim(Literal)
}

/// `"text"` or `r"text"`.
@derive(Clone)
public struct LitStr {
    token: Literal
}

/// `b"bytes"`.
@derive(Clone)
public struct LitByteStr {
    token: Literal
}

/// `c"text"`.
@derive(Clone)
public struct LitCStr {
    token: Literal
}

/// `b'x'`.
@derive(Clone)
public struct LitByte {
    token: Literal
}

/// `'x'`.
@derive(Clone)
public struct LitChar {
    token: Literal
}

/// `42`, `0xffu8`, `-1`.
@derive(Clone)
public struct LitInt {
    token: Literal
    digits: String
    suffix: String
}

/// `1.5`, `2e3f32`.
@derive(Clone)
public struct LitFloat {
    token: Literal
    digits: String
    suffix: String
}

/// `true` or `false`.
@derive(Clone)
public struct LitBool {
    public value: bool
    public span: Span
}

implement Lit {
    /// The literal `token` is.
    public func new(token: Literal) -> Lit {
        let text = token.text().toString()
        let body = text.trimStartMatches('-')
        if text.startsWith("\"") || text.startsWith("r\"") || text.startsWith("r#") {
            return Lit.Str(LitStr { token })
        }
        if text.startsWith("b\"") || text.startsWith("br") {
            return Lit.ByteStr(LitByteStr { token })
        }
        if text.startsWith("c\"") || text.startsWith("cr") {
            return Lit.CStr(LitCStr { token })
        }
        if text.startsWith("b'") {
            return Lit.Byte(LitByte { token })
        }
        if text.startsWith("'") {
            return Lit.Char(LitChar { token })
        }
        if body.chars().next().isSomeAnd(func(c) { c.isAsciiDigit() }) {
            let (digits, suffix) = splitNumber(text.asStr())
            let hex = body.startsWith("0x") || body.startsWith("0o") || body.startsWith("0b")
            let float = suffix.startsWith("f")
                || (!hex && (digits.contains('.') || digits.contains('e') || digits.contains('E')))
            if float {
                return Lit.Float(LitFloat { token, digits, suffix })
            }
            return Lit.Int(LitInt { token, digits, suffix })
        }
        Lit.Verbatim(token)
    }

    public func span(&self) -> Span {
        match self {
            Lit.Str(l) => l.token.span()
            Lit.ByteStr(l) => l.token.span()
            Lit.CStr(l) => l.token.span()
            Lit.Byte(l) => l.token.span()
            Lit.Char(l) => l.token.span()
            Lit.Int(l) => l.token.span()
            Lit.Float(l) => l.token.span()
            Lit.Bool(l) => l.span
            Lit.Verbatim(l) => l.span()
        }
    }
}

/// `text` split into its digits (without `_`) and its type suffix.
func splitNumber(text: &string) -> (String, String) {
    let suffixes = [
        "u8", "u16", "u32", "u64", "u128", "usize", "i8", "i16", "i32", "i64", "i128", "isize",
        "f16", "f32", "f64", "f128",
    ]
    for s in suffixes {
        if text.endsWith(s) && text.len() > s.len() {
            let body = &text[..text.len() - s.len()]
            // `0x1f32` is the number 0x1f32, not 0x1 with a suffix.
            let hex = body.trimStartMatches('-').startsWith("0x")
            if !(hex && s.startsWith("f")) {
                return (body.replace("_", ""), s.toString())
            }
        }
    }
    (text.replace("_", ""), String.new())
}

implement Parse for Lit {
    func parse(input: &mut ParseBuffer) -> Result<Lit> {
        if input.peekWord("true") || input.peekWord("false") {
            let value = input.peekWord("true")
            let span = input.span()
            input.next()
            return Ok(Lit.Bool(LitBool { value, span }))
        }
        // `-1` is two tokens.
        if input.peekPunct("-") {
            if let Some(TokenTree.Literal(l)) = input.peekNth(1) {
                let text = format("-{}", l.text())
                let token = Literal.withSpan(text, input.span(), input.atLineStart())
                input.next()
                input.next()
                return Ok(Lit.new(token))
            }
        }
        match input.peekTree() {
            Some(TokenTree.Literal(l)) => {
                let l = l.clone()
                input.next()
                Ok(Lit.new(l))
            }
            _ => Err(input.expected("a literal"))
        }
    }
}

implement ToTokens for Lit {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Lit.Str(l) => l.token.toTokens(tokens)
            Lit.ByteStr(l) => l.token.toTokens(tokens)
            Lit.CStr(l) => l.token.toTokens(tokens)
            Lit.Byte(l) => l.token.toTokens(tokens)
            Lit.Char(l) => l.token.toTokens(tokens)
            Lit.Int(l) => l.toTokens(tokens)
            Lit.Float(l) => l.toTokens(tokens)
            Lit.Bool(l) => l.toTokens(tokens)
            Lit.Verbatim(l) => l.toTokens(tokens)
        }
    }
}

implement LitStr {
    /// A string literal holding `value`.
    public func new(value: &string, span: Span) -> LitStr {
        var token = Literal.string(value)
        token.setSpan(span)
        LitStr { token }
    }

    /// The string, its escapes undone.
    public func value(&self) -> String { unquote(self.token.text()) }

    public func span(&self) -> Span { self.token.span() }

    public func setSpan(&mut self, span: Span) { self.token.setSpan(span) }

    /// The literal token.
    public func token(&self) -> Literal { self.token.clone() }

    /// The suffix, or `""`.
    public func suffix(&self) -> String { quotedSuffix(self.token.text()) }

    /// Parses the string's contents as a `T`, every token at the literal's
    /// span: `@serial(bound = "T: Serialize")`.
    public func parse<T: Parse>(&self) -> Result<T> {
        let tokens: TokenStream = match self.value().parse() {
            Ok(t) => t
            Err(e) => return Err(Error.new(self.span(), format("{e}").asStr()))
        }
        var input = ParseBuffer.new(respan(tokens, self.span()))
        input.end = self.span()
        let value = T.parse(&mut input)?
        input.expectEnd()?
        Ok(value)
    }
}

implement Parse for LitStr {
    func parse(input: &mut ParseBuffer) -> Result<LitStr> {
        let span = input.span()
        match input.parse<Lit>() {
            Ok(Lit.Str(s)) => Ok(s)
            Ok(_) => Err(Error.new(span, "expected a string literal"))
            Err(_) => Err(Error.new(span, "expected a string literal"))
        }
    }
}

implement ToTokens for LitStr {
    func toTokens(&self, tokens: &mut TokenStream) { self.token.toTokens(tokens) }
}

implement LitByteStr {
    public func value(&self) -> Vec<uint8> {
        let text = self.token.text()
        unquote(&text[1..]).asBytes().toVec()
    }
    public func span(&self) -> Span { self.token.span() }
}

implement ToTokens for LitByteStr {
    func toTokens(&self, tokens: &mut TokenStream) { self.token.toTokens(tokens) }
}

implement LitCStr {
    public func value(&self) -> String { unquote(&self.token.text()[1..]) }
    public func span(&self) -> Span { self.token.span() }
}

implement ToTokens for LitCStr {
    func toTokens(&self, tokens: &mut TokenStream) { self.token.toTokens(tokens) }
}

implement LitByte {
    public func value(&self) -> uint8 {
        let s = unquote(&self.token.text()[1..])
        s.asBytes()[0]
    }
    public func span(&self) -> Span { self.token.span() }
}

implement ToTokens for LitByte {
    func toTokens(&self, tokens: &mut TokenStream) { self.token.toTokens(tokens) }
}

implement LitChar {
    public func value(&self) -> char {
        match unquote(self.token.text()).chars().next() {
            Some(c) => c
            None => '\0'
        }
    }
    public func span(&self) -> Span { self.token.span() }
}

implement ToTokens for LitChar {
    func toTokens(&self, tokens: &mut TokenStream) { self.token.toTokens(tokens) }
}

implement LitInt {
    /// A literal `repr`, such as `"42"` or `"7u8"`.
    public func new(repr: &string, span: Span) -> LitInt {
        let (digits, suffix) = splitNumber(repr)
        LitInt { token: Literal.withSpan(repr.toString(), span, false), digits, suffix }
    }

    /// The digits in base 10, without `_` or suffix.
    public func base10Digits(&self) -> String {
        let d = self.digits.asStr()
        let (neg, body) = match d.stripPrefix("-") {
            Some(rest) => (true, rest)
            None => (false, d)
        }
        let (radix, digits) = if body.startsWith("0x") {
            (16u32, &body[2..])
        } else if body.startsWith("0o") {
            (8u32, &body[2..])
        } else if body.startsWith("0b") {
            (2u32, &body[2..])
        } else {
            return self.digits.clone()
        }
        var value: uint128 = 0
        for c in digits.chars() {
            value = value * radix as uint128 + c.toDigit(radix).unwrapOr(0) as uint128
        }
        if neg { format("-{value}") } else { value.toString() }
    }

    /// The value, as a `N`.
    public func base10Parse<N: FromStr>(&self) -> Result<N> {
        match self.base10Digits().parse<N>() {
            Ok(n) => Ok(n)
            Err(_) => Err(Error.new(self.span(), "number out of range"))
        }
    }

    public func suffix(&self) -> &string { self.suffix.asStr() }

    public func span(&self) -> Span { self.token.span() }

    public func token(&self) -> Literal { self.token.clone() }
}

implement ToTokens for LitInt {
    func toTokens(&self, tokens: &mut TokenStream) { pushNumber(&self.token, tokens) }
}

implement Parse for LitInt {
    func parse(input: &mut ParseBuffer) -> Result<LitInt> {
        let span = input.span()
        match input.parse<Lit>() {
            Ok(Lit.Int(n)) => Ok(n)
            _ => Err(Error.new(span, "expected an integer literal"))
        }
    }
}

implement LitFloat {
    public func base10Digits(&self) -> String { self.digits.clone() }

    public func base10Parse<N: FromStr>(&self) -> Result<N> {
        match self.digits.parse<N>() {
            Ok(n) => Ok(n)
            Err(_) => Err(Error.new(self.span(), "invalid float literal"))
        }
    }

    public func suffix(&self) -> &string { self.suffix.asStr() }

    public func span(&self) -> Span { self.token.span() }
}

implement ToTokens for LitFloat {
    func toTokens(&self, tokens: &mut TokenStream) { pushNumber(&self.token, tokens) }
}

implement LitBool {
    public func new(value: bool, span: Span) -> LitBool { LitBool { value, span } }
}

implement ToTokens for LitBool {
    func toTokens(&self, tokens: &mut TokenStream) {
        let word = if self.value { "true" } else { "false" }
        tokens.push(TokenTree.Ident(Ident.new(word, self.span)))
    }
}

/// A number as tokens: a negative one is `-` and the number.
func pushNumber(token: &Literal, tokens: &mut TokenStream) {
    let text = token.text()
    if let Some(rest) = text.stripPrefix("-") {
        tokens.push(TokenTree.Punct(Punct.withSpan('-', Spacing.Alone, token.span(), token.startsLine())))
        tokens.push(TokenTree.Literal(Literal.withSpan(rest.toString(), token.span(), false)))
    } else {
        tokens.push(TokenTree.Literal(token.clone()))
    }
}

/// What follows the closing quote of a quoted literal.
func quotedSuffix(text: &string) -> String {
    match text.rfind(func(c: char) { c == '"' || c == '\'' || c == '#' }) {
        Some(i) => text[i + 1..].toString()
        None => String.new()
    }
}

/// The contents of a quoted literal, `"…"`, `r#"…"#` or `'…'`, with
/// escapes undone.
func unquote(text: &string) -> String {
    // Raw: no escapes.
    if let Some(rest) = text.stripPrefix("r") {
        let hashes = rest.chars().takeWhile(func(c) { *c == '#' }).count()
        let start = hashes + 1
        let end = match rest.rfind('"') {
            Some(e) => e
            None => rest.len()
        }
        return rest[start..end].toString()
    }
    let quote = match text.chars().next() {
        Some(c) => c
        None => return String.new()
    }
    let end = match text.rfind(quote) {
        Some(e) => e
        None => text.len()
    }
    let body = &text[1..end]
    var out = String.new()
    var chars = body.chars().peekable()
    while let Some(c) = chars.next() {
        if c != '\\' {
            out.push(c)
            continue
        }
        match chars.next() {
            Some('n') => out.push('\n')
            Some('r') => out.push('\r')
            Some('t') => out.push('\t')
            Some('0') => out.push('\0')
            Some('\\') => out.push('\\')
            Some('\'') => out.push('\'')
            Some('"') => out.push('"')
            Some('x') => {
                var v: uint32 = 0
                for _ in 0..2 {
                    if let Some(d) = chars.next() {
                        v = v * 16 + d.toDigit(16).unwrapOr(0)
                    }
                }
                if let Some(ch) = char.fromU32(v) {
                    out.push(ch)
                }
            }
            Some('u') => {
                chars.next()
                var v: uint32 = 0
                while let Some(d) = chars.next() {
                    if d == '}' {
                        break
                    }
                    if d != '_' {
                        v = v * 16 + d.toDigit(16).unwrapOr(0)
                    }
                }
                if let Some(ch) = char.fromU32(v) {
                    out.push(ch)
                }
            }
            Some('\n') => {
                // A line continuation skips the next line's indent.
                while let Some(&w) = chars.peek() {
                    if !w.isWhitespace() {
                        break
                    }
                    chars.next()
                }
            }
            Some(other) => out.push(other)
            None => {}
        }
    }
    out
}

/// `tokens`, every one at `span`.
public func respan(tokens: TokenStream, span: Span) -> TokenStream {
    var out = TokenStream.new()
    for t in tokens {
        out.push(match t {
            TokenTree.Group(g) => {
                let inner = respan(g.stream(), span)
                TokenTree.Group(Group.withSpans(g.delimiter(), inner, span, span, span, g.startsLine(), g.closeStartsLine()))
            }
            other => {
                var other = other
                other.setSpan(span)
                other
            }
        })
    }
    out
}
