package syntax

import { Delimiter, Group, Ident, Literal, Span, ToTokens, TokenStream, TokenTree } from "macros"

/// A `struct`, `class`, `enum` or `union`, as a derive gets it
/// (`syn::DeriveInput`).
@cfg(any(feature = "derive", feature = "full"))
@derive(Clone)
public struct DeriveInput {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public data: Data
}

/// What kind of type it is, and its fields or variants.
@cfg(any(feature = "derive", feature = "full"))
@derive(Clone)
public enum Data {
    Struct(DataStruct)
    Enum(DataEnum)
    Union(DataUnion)
}

@cfg(any(feature = "derive", feature = "full"))
@derive(Clone)
public struct DataStruct {
    /// The keyword's span.
    public structToken: Span
    /// Whether it was declared `class`: a reference type.
    public isClass: bool
    public fields: Fields
}

@cfg(any(feature = "derive", feature = "full"))
@derive(Clone)
public struct DataEnum {
    public enumToken: Span
    public variants: Vec<Variant>
}

@cfg(any(feature = "derive", feature = "full"))
@derive(Clone)
public struct DataUnion {
    public unionToken: Span
    public fields: FieldsNamed
}

/// A struct's or variant's fields.
@derive(Clone)
public enum Fields {
    /// `{ a: A, b: B }`
    Named(FieldsNamed)
    /// `(A, B)`
    Unnamed(FieldsUnnamed)
    /// No fields.
    Unit
}

@derive(Clone)
public struct FieldsNamed {
    public named: Vec<Field>
    /// The braces.
    public span: Span
}

@derive(Clone)
public struct FieldsUnnamed {
    public unnamed: Vec<Field>
    /// The parentheses.
    public span: Span
}

/// A field: named in `{ … }`, unnamed in `( … )`.
@derive(Clone)
public struct Field {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public mutability: FieldMutability
    public ident: Option<Ident>
    public ty: Type
}

/// Vertex has no field mutability; kept for `syn`'s shape.
@derive(Clone)
public enum FieldMutability {
    None
}

/// An enum's variant.
@derive(Clone)
public struct Variant {
    public attrs: Vec<Attribute>
    public ident: Ident
    public fields: Fields
    /// `= 3`
    public discriminant: Option<Expr>
}

/// `public`, `internal`, or nothing (`syn::Visibility`).
@derive(Clone)
public enum Visibility {
    Public(Span)
    /// `internal`: visible in the module (Rust's `pub(crate)`).
    Internal(Span)
    /// `public(in path)`, `public(super)`.
    Restricted(VisRestricted)
    Inherited
}

@derive(Clone)
public struct VisRestricted {
    public span: Span
    public path: Path
}

/// Where a field is: its name, or its index in a tuple (`syn::Member`).
@derive(Clone, PartialEq)
public enum Member {
    Named(Ident)
    Unnamed(Index)
}

/// A tuple field's index, `0`.
@derive(Clone)
public struct Index {
    public index: uint32
    public span: Span
}

implement PartialEq for Index {
    func eq(&self, other: &Index) -> bool { self.index == other.index }
}

implement Index {
    public func new(index: uint32, span: Span) -> Index { Index { index, span } }
}

implement ToTokens for Index {
    func toTokens(&self, tokens: &mut TokenStream) {
        tokens.push(TokenTree.Literal(Literal.withSpan(self.index.toString(), self.span, false)))
    }
}

implement ToTokens for Member {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Member.Named(i) => i.toTokens(tokens)
            Member.Unnamed(i) => i.toTokens(tokens)
        }
    }
}

implement Fields {
    /// The fields, in order.
    public func iter(&self) -> Vec<&Field> {
        match self {
            Fields.Named(f) => f.named.iter().collect()
            Fields.Unnamed(f) => f.unnamed.iter().collect()
            Fields.Unit => Vec.new()
        }
    }

    /// The fields, to change.
    public func iterMut(&mut self) -> Vec<&mut Field> {
        match self {
            Fields.Named(f) => f.named.iterMut().collect()
            Fields.Unnamed(f) => f.unnamed.iterMut().collect()
            Fields.Unit => Vec.new()
        }
    }

    public func len(&self) -> uint {
        match self {
            Fields.Named(f) => f.named.len()
            Fields.Unnamed(f) => f.unnamed.len()
            Fields.Unit => 0
        }
    }

    public func isEmpty(&self) -> bool { self.len() == 0 }

    /// Each field's member: its name, or its index.
    public func members(&self) -> Vec<Member> {
        var out = Vec.new()
        for (i, f) in self.iter().iter().enumerate() {
            out.push(match &f.ident {
                Some(name) => Member.Named(name.clone())
                None => Member.Unnamed(Index.new(i as uint32, Span.callSite()))
            })
        }
        out
    }
}

implement Field {
    /// The field's member, given its index among the fields.
    public func member(&self, index: uint) -> Member {
        match &self.ident {
            Some(name) => Member.Named(name.clone())
            None => Member.Unnamed(Index.new(index as uint32, Span.callSite()))
        }
    }
}

implement Parse for Visibility {
    func parse(input: &mut ParseBuffer) -> Result<Visibility> {
        if let Some(span) = input.eatWord("internal") {
            return Ok(Visibility.Internal(span))
        }
        if let Some(span) = input.eatWord("public") {
            if input.peekGroup(Delimiter.Parenthesis) && !input.atLineStart() {
                // `public(in path)`, `public(super)`, `public(package)`.
                let fork = input.fork()
                let group = input.expectGroup(Delimiter.Parenthesis)?
                var inner = ParseBuffer.ofGroup(&group)
                inner.eatWord("in")
                if let Ok(path) = Path.parseModStyle(&mut inner) {
                    if inner.isEmpty() {
                        return Ok(Visibility.Restricted(VisRestricted { span, path }))
                    }
                }
                input.advanceTo(&fork)
            }
            return Ok(Visibility.Public(span))
        }
        Ok(Visibility.Inherited)
    }
}

implement ToTokens for Visibility {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Visibility.Public(s) => pushWord(tokens, "public", *s)
            Visibility.Internal(s) => pushWord(tokens, "internal", *s)
            Visibility.Restricted(r) => {
                pushWord(tokens, "public", r.span)
                var inner = TokenStream.new()
                if r.path.segments.len() > 1 || !["super", "package", "self"].contains(&r.path.lastIdent().name()) {
                    pushWord(&mut inner, "in", r.span)
                }
                r.path.toTokens(&mut inner)
                pushGroup(tokens, Delimiter.Parenthesis, inner, r.span)
            }
            Visibility.Inherited => {}
        }
    }
}

@cfg(any(feature = "derive", feature = "full"))
implement Parse for DeriveInput {
    func parse(input: &mut ParseBuffer) -> Result<DeriveInput> {
        let attrs = Attribute.parseOuter(input)?
        let vis = input.parse<Visibility>()?
        let keywordSpan = input.span()
        let keyword = if input.eatWord("struct").isSome() {
            "struct"
        } else if input.eatWord("class").isSome() {
            "class"
        } else if input.eatWord("enum").isSome() {
            "enum"
        } else if input.eatWord("union").isSome() {
            "union"
        } else {
            return Err(input.expected("`struct`, `class`, `enum` or `union`"))
        }
        let ident = input.parse<Ident>()?
        var generics = Generics.parseParams(input)?
        if keyword == "enum" || keyword == "union" {
            generics.parseWhereClause(input)?
            let group = input.expectGroup(Delimiter.Brace)?
            let data = if keyword == "enum" {
                Data.Enum(DataEnum { enumToken: keywordSpan, variants: parseVariants(&group)? })
            } else {
                Data.Union(DataUnion { unionToken: keywordSpan, fields: parseNamedFields(&group)? })
            }
            return Ok(DeriveInput { attrs, vis, ident, generics, data })
        }
        // `struct S where … { … }`, `struct S(A) where …`, `struct S`.
        generics.parseWhereClause(input)?
        let fields = if input.peekGroup(Delimiter.Brace) {
            Fields.Named(parseNamedFields(&input.expectGroup(Delimiter.Brace)?)?)
        } else if input.peekGroup(Delimiter.Parenthesis) {
            let f = Fields.Unnamed(parseUnnamedFields(&input.expectGroup(Delimiter.Parenthesis)?)?)
            generics.parseWhereClause(input)?
            f
        } else {
            Fields.Unit
        }
        input.eatPunct(";")
        let data = Data.Struct(DataStruct { structToken: keywordSpan, isClass: keyword == "class", fields })
        Ok(DeriveInput { attrs, vis, ident, generics, data })
    }
}

/// `{ a: A, b: B }`: fields end at a `,` or a line break.
func parseNamedFields(group: &Group) -> Result<FieldsNamed> {
    var input = ParseBuffer.ofGroup(group)
    var named = Vec.new()
    while !input.isEmpty() {
        let attrs = Attribute.parseOuter(&mut input)?
        let vis = input.parse<Visibility>()?
        let ident = input.parse<Ident>()?
        input.expectPunct(":")?
        let ty = input.parse<Type>()?
        named.push(Field { attrs, vis, mutability: FieldMutability.None, ident: Some(ident), ty })
        if !input.isEmpty() && !input.eatSeparator() {
            return Err(input.expected("`,` or a line break"))
        }
    }
    Ok(FieldsNamed { named, span: group.span() })
}

/// `(A, public B)`.
func parseUnnamedFields(group: &Group) -> Result<FieldsUnnamed> {
    var input = ParseBuffer.ofGroup(group)
    var unnamed = Vec.new()
    while !input.isEmpty() {
        let attrs = Attribute.parseOuter(&mut input)?
        let vis = input.parse<Visibility>()?
        let ty = input.parse<Type>()?
        unnamed.push(Field { attrs, vis, mutability: FieldMutability.None, ident: None, ty })
        if !input.isEmpty() && !input.eatSeparator() {
            return Err(input.expected("`,`"))
        }
    }
    Ok(FieldsUnnamed { unnamed, span: group.span() })
}

/// `{ A, B(T), C { x: X } = 3 }`: variants end at a `,` or a line break.
func parseVariants(group: &Group) -> Result<Vec<Variant>> {
    var input = ParseBuffer.ofGroup(group)
    var variants = Vec.new()
    while !input.isEmpty() {
        let attrs = Attribute.parseOuter(&mut input)?
        let ident = input.parse<Ident>()?
        var fields = Fields.Unit
        if input.peekGroup(Delimiter.Brace) && !input.atLineStart() {
            fields = Fields.Named(parseNamedFields(&input.expectGroup(Delimiter.Brace)?)?)
        } else if input.peekGroup(Delimiter.Parenthesis) && !input.atLineStart() {
            fields = Fields.Unnamed(parseUnnamedFields(&input.expectGroup(Delimiter.Parenthesis)?)?)
        }
        var discriminant: Option<Expr> = None
        if !input.atLineStart() && input.eatPunct("=").isSome() {
            discriminant = Some(input.parse<Expr>()?)
        }
        variants.push(Variant { attrs, ident, fields, discriminant })
        if !input.isEmpty() && !input.eatSeparator() {
            return Err(input.expected("`,` or a line break"))
        }
    }
    Ok(variants)
}

@cfg(any(feature = "derive", feature = "full"))
implement ToTokens for DeriveInput {
    func toTokens(&self, tokens: &mut TokenStream) {
        for a in self.attrs.iter() {
            a.toTokens(tokens)
        }
        var head = self.vis.toTokenStream()
        let span = self.ident.span()
        let keyword = match &self.data {
            Data.Struct(s) => if s.isClass { "class" } else { "struct" }
            Data.Enum(_) => "enum"
            Data.Union(_) => "union"
        }
        pushWord(&mut head, keyword, span)
        self.ident.toTokens(&mut head)
        self.generics.toTokens(&mut head)
        let whereClause = self.generics.whereClause.toTokenStream()
        match &self.data {
            Data.Struct(s) => match &s.fields {
                Fields.Unnamed(f) => {
                    f.toTokens(&mut head)
                    head.append(whereClause)
                }
                other => {
                    head.append(whereClause)
                    other.toTokens(&mut head)
                }
            }
            Data.Enum(e) => {
                head.append(whereClause)
                var inner = TokenStream.new()
                for v in e.variants.iter() {
                    inner.append(onNewLine(v.toTokenStream()))
                }
                pushGroup(&mut head, Delimiter.Brace, inner, span)
            }
            Data.Union(u) => {
                head.append(whereClause)
                u.fields.toTokens(&mut head)
            }
        }
        tokens.append(onNewLine(head))
    }
}

implement ToTokens for Fields {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Fields.Named(f) => f.toTokens(tokens)
            Fields.Unnamed(f) => f.toTokens(tokens)
            Fields.Unit => {}
        }
    }
}

implement ToTokens for FieldsNamed {
    func toTokens(&self, tokens: &mut TokenStream) {
        var inner = TokenStream.new()
        for f in self.named.iter() {
            inner.append(onNewLine(f.toTokenStream()))
        }
        pushGroup(tokens, Delimiter.Brace, inner, self.span)
    }
}

implement ToTokens for FieldsUnnamed {
    func toTokens(&self, tokens: &mut TokenStream) {
        var inner = TokenStream.new()
        pushCommaList(&mut inner, self.unnamed.asSlice(), self.span)
        pushGroup(tokens, Delimiter.Parenthesis, inner, self.span)
    }
}

implement ToTokens for Field {
    func toTokens(&self, tokens: &mut TokenStream) {
        for a in self.attrs.iter() {
            a.toTokens(tokens)
        }
        var s = self.vis.toTokenStream()
        if let Some(name) = &self.ident {
            name.toTokens(&mut s)
            pushPunct(&mut s, ":", name.span())
        }
        self.ty.toTokens(&mut s)
        // A field after an attribute goes on its own line.
        if !self.attrs.isEmpty() {
            s = onNewLine(s)
        }
        tokens.append(s)
    }
}

implement ToTokens for Variant {
    func toTokens(&self, tokens: &mut TokenStream) {
        for a in self.attrs.iter() {
            a.toTokens(tokens)
        }
        var s = self.ident.toTokenStream()
        self.fields.toTokens(&mut s)
        if let Some(d) = &self.discriminant {
            pushPunct(&mut s, "=", self.ident.span())
            d.toTokens(&mut s)
        }
        if !self.attrs.isEmpty() {
            s = onNewLine(s)
        }
        tokens.append(s)
    }
}
