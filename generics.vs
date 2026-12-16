package syntax

import { Delimiter, Ident, Span, ToTokens, TokenStream, TokenTree } from "macros"

/// `<a, T: Bound = Default, const N: uint>` and a `where` clause
/// (`syn::Generics`).
@derive(Clone)
public struct Generics {
    public params: Vec<GenericParam>
    public whereClause: Option<WhereClause>
}

/// A generic parameter.
@derive(Clone)
public enum GenericParam {
    /// `a: b`
    Lifetime(LifetimeParam)
    /// `T: Bound = Default`
    Type(TypeParam)
    /// `const N: uint = 3`
    Const(ConstParam)
}

@derive(Clone)
public struct LifetimeParam {
    public attrs: Vec<Attribute>
    public lifetime: Lifetime
    public bounds: Vec<Lifetime>
}

@derive(Clone)
public struct TypeParam {
    public attrs: Vec<Attribute>
    public ident: Ident
    public bounds: Vec<TypeParamBound>
    public default: Option<Type>
}

@derive(Clone)
public struct ConstParam {
    public attrs: Vec<Attribute>
    public ident: Ident
    public ty: Type
    public default: Option<Expr>
}

/// `where T: Bound, a: b`.
@derive(Clone)
public struct WhereClause {
    public predicates: Vec<WherePredicate>
}

/// One `where` predicate.
@derive(Clone)
public enum WherePredicate {
    /// `a: b + c`
    Lifetime(PredicateLifetime)
    /// `for<a> T: Bound`
    Type(PredicateType)
}

@derive(Clone)
public struct PredicateLifetime {
    public lifetime: Lifetime
    public bounds: Vec<Lifetime>
}

@derive(Clone)
public struct PredicateType {
    public lifetimes: Vec<Lifetime>
    public boundedTy: Type
    public bounds: Vec<TypeParamBound>
}

implement Generics {
    /// No parameters and no `where` clause.
    public func new() -> Generics { Generics { params: Vec.new(), whereClause: None } }

    /// The type parameters.
    public func typeParams(&self) -> Vec<&TypeParam> {
        var out = Vec.new()
        for p in self.params.iter() {
            if let GenericParam.Type(t) = p {
                out.push(t)
            }
        }
        out
    }

    /// The type parameters, to change.
    public func typeParamsMut(&mut self) -> Vec<&mut TypeParam> {
        var out = Vec.new()
        for p in self.params.iterMut() {
            if let GenericParam.Type(t) = p {
                out.push(t)
            }
        }
        out
    }

    /// The lifetime parameters.
    public func lifetimes(&self) -> Vec<&LifetimeParam> {
        var out = Vec.new()
        for p in self.params.iter() {
            if let GenericParam.Lifetime(l) = p {
                out.push(l)
            }
        }
        out
    }

    /// The const parameters.
    public func constParams(&self) -> Vec<&ConstParam> {
        var out = Vec.new()
        for p in self.params.iter() {
            if let GenericParam.Const(c) = p {
                out.push(c)
            }
        }
        out
    }

    /// The `where` clause, made empty if there's none, to add to.
    public func makeWhereClause(&mut self) -> &mut WhereClause {
        if self.whereClause.isNone() {
            self.whereClause = Some(WhereClause { predicates: Vec.new() })
        }
        self.whereClause.asMut().unwrap()
    }

    /// The pieces an `implement` for the type needs: `implement<…>`, the
    /// type's arguments `Name<…>`, and the `where` clause
    /// (`syn::Generics::split_for_impl`).
    public func splitForImpl(&self) -> (ImplGenerics, TypeGenerics, Option<WhereClause>) {
        (ImplGenerics { params: self.params.clone() }, TypeGenerics { params: self.params.clone() }, self.whereClause.clone())
    }

    /// Parses `<…>` if it's next; nothing makes empty generics. The `where`
    /// clause is parsed by `parseWhereClause`, where the item has one.
    public func parseParams(input: &mut ParseBuffer) -> Result<Generics> {
        var g = Generics.new()
        if !input.peekPunct("<") {
            return Ok(g)
        }
        input.next()
        while !input.peekPunct(">") {
            let attrs = Attribute.parseOuter(input)?
            if input.eatWord("const").isSome() {
                let ident = input.parse<Ident>()?
                input.expectPunct(":")?
                let ty = input.parse<Type>()?
                var default: Option<Expr> = None
                if input.eatPunct("=").isSome() {
                    default = Some(parseConstDefault(input)?)
                }
                g.params.push(GenericParam.Const(ConstParam { attrs, ident, ty, default }))
            } else if let Some(TokenTree.Ident(i)) = input.peekTree() {
                if isLifetimeName(i.name()) {
                    let lifetime = input.parse<Lifetime>()?
                    var bounds = Vec.new()
                    if input.eatPunct(":").isSome() {
                        bounds = parseLifetimeBounds(input)?
                    }
                    g.params.push(GenericParam.Lifetime(LifetimeParam { attrs, lifetime, bounds }))
                } else {
                    let ident = input.parse<Ident>()?
                    var bounds = Vec.new()
                    if input.eatPunct(":").isSome() && !input.peekPunct(",") && !input.peekPunct(">") {
                        bounds = parseBounds(input)?
                    }
                    var default: Option<Type> = None
                    if input.eatPunct("=").isSome() {
                        default = Some(input.parse<Type>()?)
                    }
                    g.params.push(GenericParam.Type(TypeParam { attrs, ident, bounds, default }))
                }
            } else {
                return Err(input.expected("a generic parameter"))
            }
            if input.eatPunct(",").isNone() {
                break
            }
        }
        input.expectPunct(">")?
        Ok(g)
    }

    /// Parses a `where` clause into these generics, if one is next.
    public func parseWhereClause(&mut self, input: &mut ParseBuffer) -> Result<()> {
        if input.peekWord("where") {
            self.whereClause = Some(input.parse<WhereClause>()?)
        }
        Ok(())
    }
}

implement Parse for Generics {
    func parse(input: &mut ParseBuffer) -> Result<Generics> {
        var g = Generics.parseParams(input)?
        g.parseWhereClause(input)?
        Ok(g)
    }
}

func parseConstDefault(input: &mut ParseBuffer) -> Result<Expr> {
    if input.peekGroup(Delimiter.Brace) {
        return Ok(Expr.Verbatim(TokenStream.from(input.next().unwrap())))
    }
    Ok(Expr.Lit(ExprLit { lit: input.parse<Lit>()? }))
}

func parseLifetimeBounds(input: &mut ParseBuffer) -> Result<Vec<Lifetime>> {
    var bounds = vec[input.parse<Lifetime>()?]
    while input.eatPunct("+").isSome() {
        bounds.push(input.parse<Lifetime>()?)
    }
    Ok(bounds)
}

implement Parse for WhereClause {
    /// `where` and predicates separated by `,`, up to a `{`, a line that
    /// doesn't continue the list, or the end.
    func parse(input: &mut ParseBuffer) -> Result<WhereClause> {
        input.expectWord("where")?
        var predicates = Vec.new()
        loop {
            if input.isEmpty() || input.peekGroup(Delimiter.Brace) {
                break
            }
            predicates.push(input.parse<WherePredicate>()?)
            if input.eatPunct(",").isNone() {
                break
            }
        }
        Ok(WhereClause { predicates })
    }
}

implement Parse for WherePredicate {
    func parse(input: &mut ParseBuffer) -> Result<WherePredicate> {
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
        if lifetimes.isEmpty()
            && let Some(TokenTree.Ident(i)) = input.peekTree()
            && isLifetimeName(i.name())
            && input.peekPunctAt(1, ":")
        {
            let lifetime = input.parse<Lifetime>()?
            input.expectPunct(":")?
            let bounds = parseLifetimeBounds(input)?
            return Ok(WherePredicate.Lifetime(PredicateLifetime { lifetime, bounds }))
        }
        let boundedTy = input.parse<Type>()?
        input.expectPunct(":")?
        let bounds = parseBounds(input)?
        Ok(WherePredicate.Type(PredicateType { lifetimes, boundedTy, bounds }))
    }
}

/// `implement<…>`'s part of a type's generics: the parameters with their
/// bounds, without defaults.
@derive(Clone)
public struct ImplGenerics {
    params: Vec<GenericParam>
}

/// A type's own arguments, `Name<a, T, N>`.
@derive(Clone)
public struct TypeGenerics {
    params: Vec<GenericParam>
}

implement ToTokens for ImplGenerics {
    func toTokens(&self, tokens: &mut TokenStream) {
        if self.params.isEmpty() {
            return
        }
        let span = Span.callSite()
        pushPunct(tokens, "<", span)
        var first = true
        for p in self.params.iter() {
            if !first {
                pushPunct(tokens, ",", span)
            }
            first = false
            match p {
                GenericParam.Lifetime(l) => {
                    l.lifetime.toTokens(tokens)
                    pushLifetimeBounds(tokens, l.bounds.asSlice())
                }
                GenericParam.Type(t) => {
                    t.ident.toTokens(tokens)
                    if !t.bounds.isEmpty() {
                        pushPunct(tokens, ":", span)
                        pushBounds(tokens, t.bounds.asSlice())
                    }
                }
                GenericParam.Const(c) => {
                    pushWord(tokens, "const", span)
                    c.ident.toTokens(tokens)
                    pushPunct(tokens, ":", span)
                    c.ty.toTokens(tokens)
                }
            }
        }
        pushPunct(tokens, ">", span)
    }
}

implement ToTokens for TypeGenerics {
    func toTokens(&self, tokens: &mut TokenStream) {
        if self.params.isEmpty() {
            return
        }
        let span = Span.callSite()
        pushPunct(tokens, "<", span)
        var first = true
        for p in self.params.iter() {
            if !first {
                pushPunct(tokens, ",", span)
            }
            first = false
            match p {
                GenericParam.Lifetime(l) => l.lifetime.toTokens(tokens)
                GenericParam.Type(t) => t.ident.toTokens(tokens)
                GenericParam.Const(c) => c.ident.toTokens(tokens)
            }
        }
        pushPunct(tokens, ">", span)
    }
}

/// The generics as declared: `<a, T: Bound = Default>`, without `where`.
implement ToTokens for Generics {
    func toTokens(&self, tokens: &mut TokenStream) {
        if self.params.isEmpty() {
            return
        }
        let span = Span.callSite()
        pushPunct(tokens, "<", span)
        var first = true
        for p in self.params.iter() {
            if !first {
                pushPunct(tokens, ",", span)
            }
            first = false
            p.toTokens(tokens)
        }
        pushPunct(tokens, ">", span)
    }
}

implement ToTokens for GenericParam {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            GenericParam.Lifetime(l) => {
                l.lifetime.toTokens(tokens)
                pushLifetimeBounds(tokens, l.bounds.asSlice())
            }
            GenericParam.Type(t) => {
                t.ident.toTokens(tokens)
                if !t.bounds.isEmpty() {
                    pushPunct(tokens, ":", span)
                    pushBounds(tokens, t.bounds.asSlice())
                }
                if let Some(d) = &t.default {
                    pushPunct(tokens, "=", span)
                    d.toTokens(tokens)
                }
            }
            GenericParam.Const(c) => {
                pushWord(tokens, "const", span)
                c.ident.toTokens(tokens)
                pushPunct(tokens, ":", span)
                c.ty.toTokens(tokens)
                if let Some(d) = &c.default {
                    pushPunct(tokens, "=", span)
                    d.toTokens(tokens)
                }
            }
        }
    }
}

func pushLifetimeBounds(tokens: &mut TokenStream, bounds: &[Lifetime]) {
    if bounds.isEmpty() {
        return
    }
    pushPunct(tokens, ":", Span.callSite())
    var first = true
    for b in bounds {
        if !first {
            pushPunct(tokens, "+", Span.callSite())
        }
        first = false
        b.toTokens(tokens)
    }
}

/// `where …`; nothing for no predicates.
implement ToTokens for WhereClause {
    func toTokens(&self, tokens: &mut TokenStream) {
        if self.predicates.isEmpty() {
            return
        }
        pushWord(tokens, "where", Span.callSite())
        pushCommaList(tokens, self.predicates.asSlice(), Span.callSite())
    }
}

implement ToTokens for WherePredicate {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            WherePredicate.Lifetime(l) => {
                l.lifetime.toTokens(tokens)
                pushLifetimeBounds(tokens, l.bounds.asSlice())
            }
            WherePredicate.Type(t) => {
                if !t.lifetimes.isEmpty() {
                    pushWord(tokens, "for", span)
                    pushPunct(tokens, "<", span)
                    pushCommaList(tokens, t.lifetimes.asSlice(), span)
                    pushPunct(tokens, ">", span)
                }
                t.boundedTy.toTokens(tokens)
                pushPunct(tokens, ":", span)
                pushBounds(tokens, t.bounds.asSlice())
            }
        }
    }
}
