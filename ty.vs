package syntax

import { Delimiter, Group, Ident, Span, ToTokens, TokenStream, TokenTree } from "macros"
import { Box } from "boxed"

// ---------------------------------------------------------------------------
// Paths
// ---------------------------------------------------------------------------

/// `a.b.C<T>` (`syn::Path`).
@derive(Clone)
public struct Path {
    public segments: Vec<PathSegment>
}

/// One part of a path: a name and its generic arguments.
@derive(Clone)
public struct PathSegment {
    public ident: Ident
    public arguments: PathArguments
}

/// A segment's arguments: none, `<…>`, or `(…) -> T` (as in `Fn(T) -> U`).
@derive(Clone)
public enum PathArguments {
    None
    AngleBracketed(AngleBracketedGenericArguments)
    Parenthesized(ParenthesizedGenericArguments)
}

/// `<a, T, Item = U, 3>`.
@derive(Clone)
public struct AngleBracketedGenericArguments {
    public args: Vec<GenericArgument>
}

/// `(A, B) -> C`, in `Fn(A, B) -> C`.
@derive(Clone)
public struct ParenthesizedGenericArguments {
    public inputs: Vec<Type>
    public output: ReturnType
}

/// One generic argument.
@derive(Clone)
public enum GenericArgument {
    Lifetime(Lifetime)
    Type(Type)
    /// A constant: a literal, or a block `{ n }`.
    Const(Expr)
    /// `Item = T`.
    AssocType(AssocType)
}

/// `Item = T`.
@derive(Clone)
public struct AssocType {
    public ident: Ident
    public ty: Type
}

/// What a function type returns: nothing written, or `-> T`.
@derive(Clone)
public enum ReturnType {
    Default
    Type(Box<Type>)
}

implement Path {
    /// The one-segment path `ident`.
    public func fromIdent(ident: Ident) -> Path {
        Path { segments: vec[PathSegment { ident, arguments: PathArguments.None }] }
    }

    /// Whether it's the single name `name`, with no arguments.
    public func isIdent(&self, name: &string) -> bool {
        match self.getIdent() {
            Some(i) => i == name
            None => false
        }
    }

    /// The name, for a one-segment path without arguments.
    public func getIdent(&self) -> Option<&Ident> {
        if self.segments.len() == 1 {
            if let PathArguments.None = self.segments[0].arguments {
                return Some(&self.segments[0].ident)
            }
        }
        None
    }

    /// The last segment's name.
    public func lastIdent(&self) -> &Ident { &self.segments[self.segments.len() - 1].ident }

    public func span(&self) -> Span { self.segments[0].ident.span() }

    /// Parses a path whose segments may be keywords and have no arguments:
    /// an attribute's (`syn`'s `parse_mod_style`).
    public func parseModStyle(input: &mut ParseBuffer) -> Result<Path> {
        var segments = vec[PathSegment { ident: input.parseAnyIdent()?, arguments: PathArguments.None }]
        while input.peekPunct(".") && !input.peekPunct("..") {
            input.next()
            segments.push(PathSegment { ident: input.parseAnyIdent()?, arguments: PathArguments.None })
        }
        Ok(Path { segments })
    }

    /// The path as text, `a.b.C`, without arguments.
    public func toText(&self) -> String {
        var out = String.new()
        for (i, s) in self.segments.iter().enumerate() {
            if i > 0 {
                out.push('.')
            }
            out.pushStr(s.ident.name())
        }
        out
    }
}

implement Parse for Path {
    func parse(input: &mut ParseBuffer) -> Result<Path> {
        var segments = vec[parseSegment(input)?]
        while input.peekPunct(".") && !input.peekPunct("..") && !input.atLineStartAfter(1) {
            if !matchesIdent(input.peekNth(1)) {
                break
            }
            input.next()
            segments.push(parseSegment(input)?)
        }
        Ok(Path { segments })
    }
}

implement ParseBuffer {
    /// Whether the token `n` after the next starts a line.
    public func atLineStartAfter(&self, n: uint) -> bool {
        match self.peekNth(n) {
            Some(t) => t.startsLine()
            None => false
        }
    }
}

func matchesIdent(t: Option<&TokenTree>) -> bool {
    match t {
        Some(TokenTree.Ident(_)) => true
        _ => false
    }
}

/// A name (`Self` and `self` too), then `<…>` or `(…) -> T` if they follow.
func parseSegment(input: &mut ParseBuffer) -> Result<PathSegment> {
    let ident = match input.peekTree() {
        Some(TokenTree.Ident(i)) => {
            if isKeyword(i.name()) && !i.isRaw() && !["Self", "self", "crate", "super"].contains(&i.name()) {
                return Err(input.expected("a path"))
            }
            let i = i.clone()
            input.next()
            i
        }
        _ => return Err(input.expected("a path"))
    }
    var arguments = PathArguments.None
    if input.peekPunct("<") && !input.peekPunct("<=") && !input.peekPunct("<<") {
        input.next()
        var args = Vec.new()
        while !input.peekPunct(">") {
            if input.isEmpty() {
                return Err(input.expected("`>`"))
            }
            args.push(parseGenericArgument(input)?)
            if input.eatPunct(",").isNone() {
                break
            }
        }
        input.expectPunct(">")?
        arguments = PathArguments.AngleBracketed(AngleBracketedGenericArguments { args })
    } else if input.peekGroup(Delimiter.Parenthesis) && ["Fn", "FnMut", "FnOnce", "AsyncFn", "AsyncFnMut", "AsyncFnOnce"].contains(&ident.name()) {
        let group = input.expectGroup(Delimiter.Parenthesis)?
        var inner = ParseBuffer.ofGroup(&group)
        let inputs = parseTypeList(&mut inner)?
        let output = parseReturnType(input)?
        arguments = PathArguments.Parenthesized(ParenthesizedGenericArguments { inputs, output })
    }
    Ok(PathSegment { ident, arguments })
}

func parseGenericArgument(input: &mut ParseBuffer) -> Result<GenericArgument> {
    if let Some(TokenTree.Ident(i)) = input.peekTree() {
        // `a` in `Highlight<a>`.
        if isLifetimeName(i.name()) && (input.peekPunctAt(1, ",") || input.peekPunctAt(1, ">")) {
            return Ok(GenericArgument.Lifetime(input.parse<Lifetime>()?))
        }
        // `Item = T`
        if input.peekPunctAt(1, "=") && !input.peekPunctAt(1, "==") {
            let ident = input.parseAnyIdent()?
            input.next()
            let ty = input.parse<Type>()?
            return Ok(GenericArgument.AssocType(AssocType { ident, ty }))
        }
    }
    if input.peekLiteral() || input.peekGroup(Delimiter.Brace) {
        let expr = if input.peekGroup(Delimiter.Brace) {
            Expr.Verbatim(TokenStream.from(input.next().unwrap()))
        } else {
            Expr.Lit(ExprLit { lit: input.parse<Lit>()? })
        }
        return Ok(GenericArgument.Const(expr))
    }
    Ok(GenericArgument.Type(input.parse<Type>()?))
}

func parseReturnType(input: &mut ParseBuffer) -> Result<ReturnType> {
    if input.eatPunct("->").isSome() {
        return Ok(ReturnType.Type(Box.new(input.parse<Type>()?)))
    }
    Ok(ReturnType.Default)
}

/// Types separated by `,`, to the end of `input`.
func parseTypeList(input: &mut ParseBuffer) -> Result<Vec<Type>> {
    var out = Vec.new()
    while !input.isEmpty() {
        out.push(input.parse<Type>()?)
        if input.eatPunct(",").isNone() {
            break
        }
    }
    input.expectEnd()?
    Ok(out)
}

implement ToTokens for Path {
    func toTokens(&self, tokens: &mut TokenStream) {
        for (i, s) in self.segments.iter().enumerate() {
            if i > 0 {
                pushPunct(tokens, ".", s.ident.span())
            }
            s.toTokens(tokens)
        }
    }
}

implement ToTokens for PathSegment {
    func toTokens(&self, tokens: &mut TokenStream) {
        self.ident.toTokens(tokens)
        self.arguments.toTokens(tokens)
    }
}

implement ToTokens for PathArguments {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            PathArguments.None => {}
            PathArguments.AngleBracketed(a) => a.toTokens(tokens)
            PathArguments.Parenthesized(p) => {
                var inner = TokenStream.new()
                pushCommaList(&mut inner, p.inputs.asSlice(), Span.callSite())
                pushGroup(tokens, Delimiter.Parenthesis, inner, Span.callSite())
                p.output.toTokens(tokens)
            }
        }
    }
}

implement ToTokens for AngleBracketedGenericArguments {
    func toTokens(&self, tokens: &mut TokenStream) {
        pushPunct(tokens, "<", Span.callSite())
        pushCommaList(tokens, self.args.asSlice(), Span.callSite())
        pushPunct(tokens, ">", Span.callSite())
    }
}

implement ToTokens for GenericArgument {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            GenericArgument.Lifetime(l) => l.toTokens(tokens)
            GenericArgument.Type(t) => t.toTokens(tokens)
            GenericArgument.Const(e) => e.toTokens(tokens)
            GenericArgument.AssocType(a) => {
                a.ident.toTokens(tokens)
                pushPunct(tokens, "=", a.ident.span())
                a.ty.toTokens(tokens)
            }
        }
    }
}

implement ToTokens for ReturnType {
    func toTokens(&self, tokens: &mut TokenStream) {
        if let ReturnType.Type(t) = self {
            pushPunct(tokens, "->", Span.callSite())
            t.toTokens(tokens)
        }
    }
}

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

/// A type (`syn::Type`), in Vertex's syntax.
@derive(Clone)
public enum Type {
    /// `[T; n]`
    Array(TypeArray)
    /// `func(A, B) -> C`, a function value.
    Fn(TypeFn)
    /// `impl Trait`
    ImplTrait(TypeImplTrait)
    /// `_`
    Infer(Span)
    /// `(T)`
    Paren(TypeParen)
    /// `a.b.C<T>`, `Self`, `T.Item`
    Path(TypePath)
    /// `*const T`, `*mut T`
    Ptr(TypePtr)
    /// `&a mut T`
    Reference(TypeReference)
    /// `[T]`
    Slice(TypeSlice)
    /// `dyn Trait + Send`
    TraitObject(TypeTraitObject)
    /// `(A, B)`, `()`
    Tuple(TypeTuple)
    /// Tokens `syntax` keeps as they are.
    Verbatim(TokenStream)
}

@derive(Clone)
public struct TypeArray {
    public elem: Box<Type>
    public len: Expr
}

@derive(Clone)
public struct TypeFn {
    public inputs: Vec<Type>
    public output: ReturnType
}

@derive(Clone)
public struct TypeImplTrait {
    public bounds: Vec<TypeParamBound>
}

@derive(Clone)
public struct TypeParen {
    public elem: Box<Type>
}

@derive(Clone)
public struct TypePath {
    public path: Path
}

@derive(Clone)
public struct TypePtr {
    public mutable: bool
    public elem: Box<Type>
}

@derive(Clone)
public struct TypeReference {
    public lifetime: Option<Lifetime>
    public mutable: bool
    public elem: Box<Type>
}

@derive(Clone)
public struct TypeSlice {
    public elem: Box<Type>
}

@derive(Clone)
public struct TypeTraitObject {
    public bounds: Vec<TypeParamBound>
}

@derive(Clone)
public struct TypeTuple {
    public elems: Vec<Type>
}

implement Type {
    /// The type named by `path`.
    public func fromPath(path: Path) -> Type { Type.Path(TypePath { path }) }

    /// Whether it's the unit type `()`.
    public func isUnit(&self) -> bool {
        match self {
            Type.Tuple(t) => t.elems.isEmpty()
            _ => false
        }
    }
}

implement Parse for Type {
    func parse(input: &mut ParseBuffer) -> Result<Type> {
        // `&a mut T`
        if input.peekPunct("&") {
            input.next()
            var lifetime: Option<Lifetime> = None
            if let Some(TokenTree.Ident(i)) = input.peekTree() {
                if isLifetimeName(i.name()) && startsType(input.peekNth(1)) && !input.atLineStartAfter(1) {
                    lifetime = Some(input.parse<Lifetime>()?)
                }
            }
            let mutable = input.eatWord("mut").isSome()
            let elem = input.parse<Type>()?
            return Ok(Type.Reference(TypeReference { lifetime, mutable, elem: Box.new(elem) }))
        }
        // `*const T`, `*mut T`
        if input.peekPunct("*") {
            input.next()
            let mutable = if input.eatWord("mut").isSome() {
                true
            } else {
                input.expectWord("const")?
                false
            }
            let elem = input.parse<Type>()?
            return Ok(Type.Ptr(TypePtr { mutable, elem: Box.new(elem) }))
        }
        if input.peekGroup(Delimiter.Bracket) {
            let group = input.expectGroup(Delimiter.Bracket)?
            var inner = ParseBuffer.ofGroup(&group)
            let elem = Box.new(inner.parse<Type>()?)
            if inner.eatPunct(";").isSome() {
                let len = inner.parse<Expr>()?
                inner.expectEnd()?
                return Ok(Type.Array(TypeArray { elem, len }))
            }
            inner.expectEnd()?
            return Ok(Type.Slice(TypeSlice { elem }))
        }
        if input.peekGroup(Delimiter.Parenthesis) {
            let group = input.expectGroup(Delimiter.Parenthesis)?
            var inner = ParseBuffer.ofGroup(&group)
            var elems = Vec.new()
            var trailing = false
            while !inner.isEmpty() {
                elems.push(inner.parse<Type>()?)
                trailing = inner.eatPunct(",").isSome()
                if !trailing {
                    break
                }
            }
            inner.expectEnd()?
            if elems.len() == 1 && !trailing {
                return Ok(Type.Paren(TypeParen { elem: Box.new(elems.remove(0)) }))
            }
            return Ok(Type.Tuple(TypeTuple { elems }))
        }
        // `func(A) -> B`
        if input.peekWord("func") {
            input.next()
            let group = input.expectGroup(Delimiter.Parenthesis)?
            var inner = ParseBuffer.ofGroup(&group)
            let inputs = parseTypeList(&mut inner)?
            let output = parseReturnType(input)?
            return Ok(Type.Fn(TypeFn { inputs, output }))
        }
        if input.eatWord("dyn").isSome() {
            return Ok(Type.TraitObject(TypeTraitObject { bounds: parseBounds(input)? }))
        }
        if input.eatWord("impl").isSome() {
            return Ok(Type.ImplTrait(TypeImplTrait { bounds: parseBounds(input)? }))
        }
        if input.peekWord("_") {
            let span = input.span()
            input.next()
            return Ok(Type.Infer(span))
        }
        match input.peekTree() {
            Some(TokenTree.Ident(_)) => Ok(Type.Path(TypePath { path: input.parse<Path>()? }))
            _ => Err(input.expected("a type"))
        }
    }
}

/// Whether `t` can start a type, after a lifetime: `&a T`.
func startsType(t: Option<&TokenTree>) -> bool {
    match t {
        Some(TokenTree.Ident(_)) => true
        Some(TokenTree.Group(g)) => g.delimiter() != Delimiter.Brace
        Some(TokenTree.Punct(p)) => p.asChar() == '&' || p.asChar() == '*'
        _ => false
    }
}

implement ToTokens for Type {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            Type.Array(a) => {
                var inner = a.elem.toTokenStream()
                pushPunct(&mut inner, ";", span)
                a.len.toTokens(&mut inner)
                pushGroup(tokens, Delimiter.Bracket, inner, span)
            }
            Type.Fn(f) => {
                pushWord(tokens, "func", span)
                var inner = TokenStream.new()
                pushCommaList(&mut inner, f.inputs.asSlice(), span)
                pushGroup(tokens, Delimiter.Parenthesis, inner, span)
                f.output.toTokens(tokens)
            }
            Type.ImplTrait(t) => {
                pushWord(tokens, "impl", span)
                pushBounds(tokens, t.bounds.asSlice())
            }
            Type.Infer(s) => pushWord(tokens, "_", *s)
            Type.Paren(p) => pushGroup(tokens, Delimiter.Parenthesis, p.elem.toTokenStream(), span)
            Type.Path(p) => p.path.toTokens(tokens)
            Type.Ptr(p) => {
                pushPunct(tokens, "*", span)
                pushWord(tokens, if p.mutable { "mut" } else { "const" }, span)
                p.elem.toTokens(tokens)
            }
            Type.Reference(r) => {
                pushPunct(tokens, "&", span)
                r.lifetime.toTokens(tokens)
                if r.mutable {
                    pushWord(tokens, "mut", span)
                }
                r.elem.toTokens(tokens)
            }
            Type.Slice(s) => pushGroup(tokens, Delimiter.Bracket, s.elem.toTokenStream(), span)
            Type.TraitObject(t) => {
                pushWord(tokens, "dyn", span)
                pushBounds(tokens, t.bounds.asSlice())
            }
            Type.Tuple(t) => {
                var inner = TokenStream.new()
                pushCommaList(&mut inner, t.elems.asSlice(), span)
                if t.elems.len() == 1 {
                    pushPunct(&mut inner, ",", span)
                }
                pushGroup(tokens, Delimiter.Parenthesis, inner, span)
            }
            Type.Verbatim(v) => v.toTokens(tokens)
        }
    }
}

// ---------------------------------------------------------------------------
// Bounds
// ---------------------------------------------------------------------------

/// One bound: a trait or a lifetime.
@derive(Clone)
public enum TypeParamBound {
    Trait(TraitBound)
    Lifetime(Lifetime)
}

/// `Trait`, `?Sized`, `for<a> Fn(&a T)`.
@derive(Clone)
public struct TraitBound {
    /// `?Sized`
    public maybe: bool
    /// `for<a>`
    public lifetimes: Vec<Lifetime>
    public path: Path
}

/// `A + B + a`, to where no `+` follows.
public func parseBounds(input: &mut ParseBuffer) -> Result<Vec<TypeParamBound>> {
    var bounds = Vec.new()
    loop {
        bounds.push(input.parse<TypeParamBound>()?)
        if input.eatPunct("+").isNone() {
            break
        }
    }
    Ok(bounds)
}

implement Parse for TypeParamBound {
    func parse(input: &mut ParseBuffer) -> Result<TypeParamBound> {
        if let Some(TokenTree.Ident(i)) = input.peekTree() {
            let pathLike = input.peekPunctAt(1, ".") || input.peekPunctAt(1, "<") || input.peekGroupAt(1, Delimiter.Parenthesis)
            if isLifetimeName(i.name()) && !pathLike && !input.peekWord("for") {
                return Ok(TypeParamBound.Lifetime(input.parse<Lifetime>()?))
            }
        }
        // `(Bound)`
        if input.peekGroup(Delimiter.Parenthesis) {
            let group = input.expectGroup(Delimiter.Parenthesis)?
            var inner = ParseBuffer.ofGroup(&group)
            let b = inner.parse<TypeParamBound>()?
            inner.expectEnd()?
            return Ok(b)
        }
        let maybe = input.eatPunct("?").isSome()
        var lifetimes = Vec.new()
        if input.peekWord("for") && input.peekPunctAt(1, "<") {
            input.next()
            input.next()
            while !input.peekPunct(">") {
                lifetimes.push(input.parse<Lifetime>()?)
                if input.eatPunct(",").isNone() {
                    break
                }
            }
            input.expectPunct(">")?
        }
        let path = input.parse<Path>()?
        Ok(TypeParamBound.Trait(TraitBound { maybe, lifetimes, path }))
    }
}

implement ParseBuffer {
    /// Whether the token `n` after the next is a group with `delimiter`.
    public func peekGroupAt(&self, n: uint, delimiter: Delimiter) -> bool {
        match self.peekNth(n) {
            Some(TokenTree.Group(g)) => g.delimiter() == delimiter
            _ => false
        }
    }
}

/// Appends `A + B`.
public func pushBounds(tokens: &mut TokenStream, bounds: &[TypeParamBound]) {
    var first = true
    for b in bounds {
        if !first {
            pushPunct(tokens, "+", Span.callSite())
        }
        first = false
        b.toTokens(tokens)
    }
}

implement ToTokens for TypeParamBound {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            TypeParamBound.Lifetime(l) => l.toTokens(tokens)
            TypeParamBound.Trait(t) => t.toTokens(tokens)
        }
    }
}

implement ToTokens for TraitBound {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        if self.maybe {
            pushPunct(tokens, "?", span)
        }
        if !self.lifetimes.isEmpty() {
            pushWord(tokens, "for", span)
            pushPunct(tokens, "<", span)
            pushCommaList(tokens, self.lifetimes.asSlice(), span)
            pushPunct(tokens, ">", span)
        }
        self.path.toTokens(tokens)
    }
}
