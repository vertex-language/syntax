package syntax

import { Delimiter, Group, Span, ToTokens, TokenStream, TokenTree } from "macros"

/// `@name`, `@name(…)` or `@name = value` (`syn::Attribute`). A doc comment
/// is `@doc = "text"`.
@derive(Clone)
public struct Attribute {
    /// The `@`.
    public at: Span
    public meta: Meta
}

/// What an attribute says (`syn::Meta`).
@derive(Clone)
public enum Meta {
    /// `@name`
    Path(Path)
    /// `@name(tokens)`
    List(MetaList)
    /// `@name = value`
    NameValue(MetaNameValue)
}

/// `name(tokens)`.
@derive(Clone)
public struct MetaList {
    public path: Path
    public delimiter: Delimiter
    public tokens: TokenStream
    /// The group, `(…)`.
    public span: Span
}

/// `name = value`.
@derive(Clone)
public struct MetaNameValue {
    public path: Path
    public value: Expr
}

implement Attribute {
    /// Every attribute that's next (`Attribute::parse_outer`).
    public func parseOuter(input: &mut ParseBuffer) -> Result<Vec<Attribute>> {
        var attrs = Vec.new()
        while input.peekPunct("@") {
            let at = input.span()
            input.next()
            attrs.push(Attribute { at, meta: input.parse<Meta>()? })
        }
        Ok(attrs)
    }

    /// The attribute's name.
    public func path(&self) -> &Path { self.meta.path() }

    /// Parses the tokens in `@name(…)` as a `T` (`Attribute::parse_args`).
    public func parseArgs<T: Parse>(&self) -> Result<T> {
        match &self.meta {
            Meta.List(list) => {
                var input = ParseBuffer.new(list.tokens.clone())
                input.end = list.span
                let value = T.parse(&mut input)?
                input.expectEnd()?
                Ok(value)
            }
            _ => Err(Error.new(self.path().span(), format("expected `@{}(…)`", self.path().toText()).asStr()))
        }
    }

    /// Goes through the comma-separated `name`, `name = value` and
    /// `name(…)` in `@attr(…)`, calling `f` for each with the name parsed
    /// (`Attribute::parse_nested_meta`). `f` parses the rest of the item,
    /// with `meta.value()` for `= value` or `meta.parseNestedMeta(…)` for
    /// `(…)`.
    public func parseNestedMeta<F: FnMut(&mut ParseNestedMeta) -> Result<()>>(&self, f: F) -> Result<()> {
        match &self.meta {
            Meta.List(list) => {
                var input = ParseBuffer.new(list.tokens.clone())
                input.end = list.span
                parseNestedMetaIn(input, f)
            }
            _ => Err(Error.new(self.path().span(), format("expected `@{}(…)`", self.path().toText()).asStr()))
        }
    }

    /// For `@doc = "text"`: the text.
    public func docText(&self) -> Option<String> {
        if let Meta.NameValue(nv) = &self.meta
            && nv.path.isIdent("doc")
            && let Expr.Lit(ExprLit { lit: Lit.Str(s) }) = &nv.value
        {
            return Some(s.value())
        }
        None
    }
}

implement Meta {
    public func path(&self) -> &Path {
        match self {
            Meta.Path(p) => p
            Meta.List(l) => &l.path
            Meta.NameValue(nv) => &nv.path
        }
    }

    /// Fails unless it's a plain `name`.
    public func requirePathOnly(&self) -> Result<&Path> {
        match self {
            Meta.Path(p) => Ok(p)
            other => Err(Error.new(other.path().span(), format("`{}` takes no arguments", other.path().toText()).asStr()))
        }
    }

    /// Fails unless it's `name(…)`.
    public func requireList(&self) -> Result<&MetaList> {
        match self {
            Meta.List(l) => Ok(l)
            other => Err(Error.new(other.path().span(), format("expected `{}(…)`", other.path().toText()).asStr()))
        }
    }

    /// Fails unless it's `name = value`.
    public func requireNameValue(&self) -> Result<&MetaNameValue> {
        match self {
            Meta.NameValue(nv) => Ok(nv)
            other => Err(Error.new(other.path().span(), format("expected `{} = …`", other.path().toText()).asStr()))
        }
    }
}

implement Parse for Meta {
    func parse(input: &mut ParseBuffer) -> Result<Meta> {
        let path = Path.parseModStyle(input)?
        if let Some(TokenTree.Group(g)) = input.peekTree() {
            if g.delimiter() != Delimiter.None && !input.atLineStart() {
                let g = g.clone()
                input.next()
                return Ok(Meta.List(MetaList { path, delimiter: g.delimiter(), tokens: g.stream(), span: g.span() }))
            }
        }
        if input.peekPunct("=") && !input.peekPunct("==") {
            input.next()
            return Ok(Meta.NameValue(MetaNameValue { path, value: input.parse<Expr>()? }))
        }
        Ok(Meta.Path(path))
    }
}

implement ToTokens for Attribute {
    func toTokens(&self, tokens: &mut TokenStream) {
        var s = TokenStream.new()
        pushPunct(&mut s, "@", self.at)
        self.meta.toTokens(&mut s)
        // An attribute starts its line.
        s.setStartsLine(true)
        tokens.append(s)
    }
}

implement ToTokens for Meta {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Meta.Path(p) => p.toTokens(tokens)
            Meta.List(l) => {
                l.path.toTokens(tokens)
                pushGroup(tokens, l.delimiter, l.tokens.clone(), l.span)
            }
            Meta.NameValue(nv) => {
                nv.path.toTokens(tokens)
                pushPunct(tokens, "=", nv.path.span())
                nv.value.toTokens(tokens)
            }
        }
    }
}

/// One item of `@attr(…)`, for `parseNestedMeta` (`syn::meta::ParseNestedMeta`).
public struct ParseNestedMeta {
    /// The item's name.
    public path: Path
    input: ParseBuffer
}

implement ParseNestedMeta {
    /// After `name`, takes `=` and gives the input at the value, to parse
    /// it: `let s: LitStr = meta.value()?.parse()?`.
    public func value(&mut self) -> Result<&mut ParseBuffer> {
        if self.input.eatPunct("=").isNone() || self.input.peekPunct("=") {
            return Err(self.input.expected(format("`=` after `{}`", self.path.toText()).asStr()))
        }
        Ok(&mut self.input)
    }

    /// The input after `name`, as it is.
    public func input(&mut self) -> &mut ParseBuffer { &mut self.input }

    /// For `name(…)`: goes through the items inside as `Attribute`'s
    /// `parseNestedMeta` does.
    public func parseNestedMeta<F: FnMut(&mut ParseNestedMeta) -> Result<()>>(&mut self, f: F) -> Result<()> {
        let group = self.input.expectGroup(Delimiter.Parenthesis)?
        parseNestedMetaIn(ParseBuffer.ofGroup(&group), f)
    }

    /// An error at the item's name.
    public func error(&self, message: &string) -> Error { Error.new(self.path.span(), message) }
}

func parseNestedMetaIn<F: FnMut(&mut ParseNestedMeta) -> Result<()>>(input: ParseBuffer, f: F) -> Result<()> {
    var f = f
    var input = input
    while !input.isEmpty() {
        let path = Path.parseModStyle(&mut input)?
        var meta = ParseNestedMeta { path, input }
        f(&mut meta)?
        input = meta.input
        if input.isEmpty() {
            break
        }
        if input.eatPunct(",").isNone() {
            return Err(input.expected("`,`"))
        }
    }
    Ok(())
}
