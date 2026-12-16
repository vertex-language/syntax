package syntax

// Items, behind the `full` feature (as in `syn`): what attribute macros take.
// Function bodies are split into statements; expressions in them are kept as
// their tokens (`Expr.Verbatim`) unless they're a literal or a path.

import { Delimiter, Group, Ident, Literal, Span, ToTokens, TokenStream, TokenTree } from "macros"
import { Box } from "boxed"

/// A source file: `package name` and its items (`syn::File`).
@cfg(feature = "full")
@derive(Clone)
public struct File {
    public attrs: Vec<Attribute>
    public packageName: Option<Ident>
    public items: Vec<Item>
}

/// An item (`syn::Item`).
@cfg(feature = "full")
@derive(Clone)
public enum Item {
    /// `const N: uint = 3`
    Const(ItemConst)
    /// `enum E { … }`
    Enum(ItemEnum)
    /// `func f() { … }`
    Fn(ItemFn)
    /// `extern "C" { … }`, kept as tokens.
    ForeignMod(TokenStream)
    /// `implement T { … }`, `implement Trait for T { … }`
    Impl(ItemImpl)
    /// `import { A } from "p"`
    Import(ItemImport)
    /// `macro m { … }`, or a macro call: kept as tokens.
    Macro(TokenStream)
    /// `static X: T = v`
    Static(ItemStatic)
    /// `struct S { … }`, `class C { … }`
    Struct(ItemStruct)
    /// `trait T { … }`
    Trait(ItemTrait)
    /// `type A = B`
    Type(ItemType)
    /// `union U { … }`
    Union(ItemUnion)
    /// Anything else, as written.
    Verbatim(TokenStream)
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemConst {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public ty: Type
    public expr: Expr
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemStatic {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public mutable: bool
    public ident: Ident
    public ty: Type
    public expr: Expr
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemEnum {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public variants: Vec<Variant>
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemStruct {
    public attrs: Vec<Attribute>
    public vis: Visibility
    /// Declared `class`: a reference type.
    public isClass: bool
    public ident: Ident
    public generics: Generics
    public fields: Fields
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemUnion {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public fields: FieldsNamed
}

@cfg(feature = "full")
@derive(Clone)
public struct ItemType {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public ty: Type
}

/// `import "p"`, `import { A, B as C } from "p"` or `import x from "p"`.
@cfg(feature = "full")
@derive(Clone)
public struct ItemImport {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public names: ImportNames
    /// The package's path.
    public from: LitStr
}

@cfg(feature = "full")
@derive(Clone)
public enum ImportNames {
    /// `import "p"`: the package, by its last part.
    Package
    /// `import x from "p"`: the package, as `x`.
    Alias(Ident)
    /// `import { A, B as C } from "p"`
    Names(Vec<ImportName>)
}

@cfg(feature = "full")
@derive(Clone)
public struct ImportName {
    public ident: Ident
    public rename: Option<Ident>
}

/// A function (`syn::ItemFn`).
@cfg(feature = "full")
@derive(Clone)
public struct ItemFn {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public sig: Signature
    public block: Box<Block>
}

/// `const async unsafe extern "C" func name<T>(x: T) -> R where …`.
@cfg(feature = "full")
@derive(Clone)
public struct Signature {
    public constness: bool
    public asyncness: bool
    public unsafety: bool
    /// `extern "C"`: the ABI, if one is named.
    public abi: Option<Abi>
    public ident: Ident
    public generics: Generics
    public inputs: Vec<FnArg>
    /// `...`, for a C function.
    public variadic: bool
    public output: ReturnType
}

@cfg(feature = "full")
@derive(Clone)
public struct Abi {
    public name: Option<LitStr>
}

/// A parameter: `self` in its forms, or `pattern: Type`.
@cfg(feature = "full")
@derive(Clone)
public enum FnArg {
    Receiver(Receiver)
    Typed(PatType)
}

/// `self`, `mut self`, `&self`, `&a mut self`, `self: Box<Self>`.
@cfg(feature = "full")
@derive(Clone)
public struct Receiver {
    public attrs: Vec<Attribute>
    /// `&` and its lifetime, for `&self`.
    public reference: Option<Option<Lifetime>>
    public mutable: bool
    /// `self: T`'s type.
    public explicitTy: Option<Type>
    public span: Span
}

/// `pattern: Type`.
@cfg(feature = "full")
@derive(Clone)
public struct PatType {
    public attrs: Vec<Attribute>
    public pat: Pat
    public ty: Type
}

/// A pattern (`syn::Pat`): a name or `_` is parsed, anything else kept as
/// tokens.
@cfg(feature = "full")
@derive(Clone)
public enum Pat {
    /// `x`, `mut x`, `ref x`
    Ident(PatIdent)
    /// `_`
    Wild(Span)
    /// Any other pattern, as written.
    Verbatim(TokenStream)
}

@cfg(feature = "full")
@derive(Clone)
public struct PatIdent {
    public byRef: bool
    public mutable: bool
    public ident: Ident
}

/// `{ statements }`.
@cfg(feature = "full")
@derive(Clone)
public struct Block {
    public stmts: Vec<Stmt>
    /// The braces.
    public span: Span
}

/// A statement (`syn::Stmt`).
@cfg(feature = "full")
@derive(Clone)
public enum Stmt {
    /// `let x: T = v`, `var x = v`
    Local(Local)
    /// An item in a block.
    Item(Item)
    /// An expression, and whether `;` followed it.
    Expr(Expr, bool)
}

/// `let pat: T = v else { … }`; `var` is `let mut`.
@cfg(feature = "full")
@derive(Clone)
public struct Local {
    public attrs: Vec<Attribute>
    /// Declared with `var`.
    public isVar: bool
    public pat: Pat
    public ty: Option<Type>
    public init: Option<LocalInit>
}

@cfg(feature = "full")
@derive(Clone)
public struct LocalInit {
    public expr: Expr
    /// `else { … }`
    public diverge: Option<Expr>
}

/// `implement<T> Trait for Type where … { items }` (`syn::ItemImpl`).
@cfg(feature = "full")
@derive(Clone)
public struct ItemImpl {
    public attrs: Vec<Attribute>
    public unsafety: bool
    public generics: Generics
    /// `Trait for`, and whether it's `!Trait`.
    public trait_: Option<(bool, Path)>
    public selfTy: Box<Type>
    public items: Vec<ImplItem>
}

@cfg(feature = "full")
@derive(Clone)
public enum ImplItem {
    Const(ImplItemConst)
    Fn(ImplItemFn)
    Type(ImplItemType)
    Verbatim(TokenStream)
}

@cfg(feature = "full")
@derive(Clone)
public struct ImplItemConst {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public ty: Type
    public expr: Expr
}

@cfg(feature = "full")
@derive(Clone)
public struct ImplItemFn {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public sig: Signature
    public block: Block
}

@cfg(feature = "full")
@derive(Clone)
public struct ImplItemType {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public ident: Ident
    public generics: Generics
    public ty: Type
}

/// `trait Name<T>: Super where … { items }` (`syn::ItemTrait`).
@cfg(feature = "full")
@derive(Clone)
public struct ItemTrait {
    public attrs: Vec<Attribute>
    public vis: Visibility
    public unsafety: bool
    public ident: Ident
    public generics: Generics
    public supertraits: Vec<TypeParamBound>
    public items: Vec<TraitItem>
}

@cfg(feature = "full")
@derive(Clone)
public enum TraitItem {
    Const(TraitItemConst)
    Fn(TraitItemFn)
    Type(TraitItemType)
    Verbatim(TokenStream)
}

@cfg(feature = "full")
@derive(Clone)
public struct TraitItemConst {
    public attrs: Vec<Attribute>
    public ident: Ident
    public ty: Type
    public default: Option<Expr>
}

@cfg(feature = "full")
@derive(Clone)
public struct TraitItemFn {
    public attrs: Vec<Attribute>
    public sig: Signature
    public default: Option<Block>
}

@cfg(feature = "full")
@derive(Clone)
public struct TraitItemType {
    public attrs: Vec<Attribute>
    public ident: Ident
    public generics: Generics
    public bounds: Vec<TypeParamBound>
    public default: Option<Type>
}

// ---------------------------------------------------------------------------
// Parsing
// ---------------------------------------------------------------------------

@cfg(feature = "full")
implement Parse for File {
    func parse(input: &mut ParseBuffer) -> Result<File> {
        let attrs = Attribute.parseOuter(input)?
        var packageName: Option<Ident> = None
        if input.eatWord("package").isSome() {
            packageName = Some(input.parseAnyIdent()?)
            endItem(input)?
        }
        var items = Vec.new()
        while !input.isEmpty() {
            items.push(input.parse<Item>()?)
        }
        Ok(File { attrs, packageName, items })
    }
}

/// After an item: a `;`, a line break, or the end.
@cfg(feature = "full")
func endItem(input: &mut ParseBuffer) -> Result<()> {
    if input.eatPunct(";").isSome() || input.isEmpty() || input.atLineStart() {
        return Ok(())
    }
    Err(input.expected("a line break"))
}

/// The tokens to the end of the line, and any lines that continue it.
@cfg(feature = "full")
func restOfStatement(input: &mut ParseBuffer) -> TokenStream {
    var out = TokenStream.new()
    while let Some(t) = input.peekTree() {
        if !out.isEmpty() && input.atStatementEnd() {
            break
        }
        if let TokenTree.Punct(p) = t {
            if p.asChar() == ';' {
                break
            }
        }
        out.push(input.next().unwrap())
    }
    out
}

@cfg(feature = "full")
implement Parse for Item {
    func parse(input: &mut ParseBuffer) -> Result<Item> {
        let start = input.fork()
        let attrs = Attribute.parseOuter(input)?
        let vis = input.parse<Visibility>()?
        let item = parseItemAfter(input, attrs, vis, &start)?
        endItem(input)?
        Ok(item)
    }
}

/// Whether `input` is at the start of an item (after its attributes and
/// visibility): a statement that's an item.
@cfg(feature = "full")
func startsItem(input: &ParseBuffer) -> bool {
    if input.peekPunct("@") || input.peekWord("public") || input.peekWord("internal") {
        return true
    }
    for word in ["func", "struct", "class", "enum", "trait", "implement", "import", "macro", "extern", "async"] {
        if input.peekWord(word) {
            // `async {` is a block, and `async func(…)` a closure.
            if word == "async" {
                return input.peekWordAt(1, "func") && matchesIdent(input.peekNth(2))
            }
            // `func(x) { … }` is a closure.
            if word == "func" {
                return matchesIdent(input.peekNth(1))
            }
            return true
        }
    }
    if input.peekWord("type") || input.peekWord("union") || input.peekWord("const") || input.peekWord("static") {
        return matchesIdent(input.peekNth(1)) || input.peekWordAt(1, "func") || input.peekWordAt(1, "mut")
    }
    if input.peekWord("unsafe") {
        return input.peekWordAt(1, "func") || input.peekWordAt(1, "implement") || input.peekWordAt(1, "trait") || input.peekWordAt(1, "extern")
    }
    false
}

@cfg(feature = "full")
func parseItemAfter(input: &mut ParseBuffer, attrs: Vec<Attribute>, vis: Visibility, start: &ParseBuffer) -> Result<Item> {
    if input.peekWord("struct") || input.peekWord("class") || input.peekWord("enum") || (input.peekWord("union") && matchesIdent(input.peekNth(1))) {
        let d = parseDataItem(input)?
        return Ok(match d.data {
            Data.Struct(s) => Item.Struct(ItemStruct { attrs, vis, isClass: s.isClass, ident: d.ident, generics: d.generics, fields: s.fields })
            Data.Enum(e) => Item.Enum(ItemEnum { attrs, vis, ident: d.ident, generics: d.generics, variants: e.variants })
            Data.Union(u) => Item.Union(ItemUnion { attrs, vis, ident: d.ident, generics: d.generics, fields: u.fields })
        })
    }
    if input.peekWord("implement") || (input.peekWord("unsafe") && input.peekWordAt(1, "implement")) {
        return Ok(Item.Impl(parseImpl(input, attrs)?))
    }
    if input.peekWord("trait") || (input.peekWord("unsafe") && input.peekWordAt(1, "trait")) {
        return Ok(Item.Trait(parseTrait(input, attrs, vis)?))
    }
    if input.eatWord("import").isSome() {
        return Ok(Item.Import(parseImport(input, attrs, vis)?))
    }
    if input.peekWord("type") {
        input.next()
        let ident = input.parse<Ident>()?
        var generics = Generics.parseParams(input)?
        generics.parseWhereClause(input)?
        input.expectPunct("=")?
        let ty = input.parse<Type>()?
        return Ok(Item.Type(ItemType { attrs, vis, ident, generics, ty }))
    }
    if input.peekWord("const") && !input.peekWordAt(1, "func") && !input.peekWordAt(1, "unsafe") && !input.peekWordAt(1, "async") {
        input.next()
        let ident = input.parse<Ident>()?
        let generics = Generics.parseParams(input)?
        input.expectPunct(":")?
        let ty = input.parse<Type>()?
        input.expectPunct("=")?
        let expr = Expr.Verbatim(restOfStatement(input))
        return Ok(Item.Const(ItemConst { attrs, vis, ident, generics, ty, expr: reparseExpr(expr) }))
    }
    if input.eatWord("static").isSome() {
        let mutable = input.eatWord("mut").isSome()
        let ident = input.parse<Ident>()?
        input.expectPunct(":")?
        let ty = input.parse<Type>()?
        input.expectPunct("=")?
        let expr = Expr.Verbatim(restOfStatement(input))
        return Ok(Item.Static(ItemStatic { attrs, vis, mutable, ident, ty, expr: reparseExpr(expr) }))
    }
    if peekSignature(input) {
        let sig = input.parse<Signature>()?
        let block = input.parse<Block>()?
        return Ok(Item.Fn(ItemFn { attrs, vis, sig, block: Box.new(block) }))
    }
    // `extern "C" { … }`, `unsafe extern "C" { … }`.
    if input.peekWord("extern") || input.peekWord("unsafe") {
        return Ok(Item.ForeignMod(itemTokens(input, start)))
    }
    if input.peekWord("macro") {
        return Ok(Item.Macro(itemTokens(input, start)))
    }
    // A macro call: `name(…)` or `path.name(…)`.
    if matchesIdent(input.peekTree()) {
        return Ok(Item.Macro(itemTokens(input, start)))
    }
    Err(input.expected("an item"))
}

/// The item's tokens from `start`, through the rest of its statement.
@cfg(feature = "full")
func itemTokens(input: &mut ParseBuffer, start: &ParseBuffer) -> TokenStream {
    let rest = restOfStatement(input)
    var out = TokenStream.new()
    var k = start.pos
    // The attributes and visibility already parsed.
    while k < input.pos - countTrees(&rest) {
        out.push(start.trees[k].clone())
        k += 1
    }
    out.append(rest)
    out
}

@cfg(feature = "full")
func countTrees(t: &TokenStream) -> uint {
    var n: uint = 0
    for _ in t.clone() {
        n += 1
    }
    n
}

/// A literal or path, as `Expr.parse` makes them; other tokens as they are.
@cfg(feature = "full")
func reparseExpr(e: Expr) -> Expr {
    match e {
        Expr.Verbatim(tokens) => {
            var input = ParseBuffer.new(tokens.clone())
            match input.parse<Expr>() {
                Ok(parsed) => if input.isEmpty() { parsed } else { Expr.Verbatim(tokens) }
                Err(_) => Expr.Verbatim(tokens)
            }
        }
        other => other
    }
}

@cfg(feature = "full")
func parseDataItem(input: &mut ParseBuffer) -> Result<DeriveInput> {
    // The attributes and visibility are the item's; `DeriveInput` parses
    // the rest.
    let d = input.parse<DeriveInput>()?
    Ok(d)
}

/// Whether a function signature is next.
@cfg(feature = "full")
func peekSignature(input: &ParseBuffer) -> bool {
    var k: uint = 0
    loop {
        if input.peekWordAt(k, "func") {
            return matchesIdent(input.peekNth(k + 1))
        }
        if input.peekWordAt(k, "const") || input.peekWordAt(k, "async") || input.peekWordAt(k, "unsafe") {
            k += 1
            continue
        }
        if input.peekWordAt(k, "extern") {
            k += 1
            if let Some(TokenTree.Literal(_)) = input.peekNth(k) {
                k += 1
            }
            continue
        }
        return false
    }
}

@cfg(feature = "full")
implement Parse for Signature {
    func parse(input: &mut ParseBuffer) -> Result<Signature> {
        let constness = input.eatWord("const").isSome()
        let asyncness = input.eatWord("async").isSome()
        let unsafety = input.eatWord("unsafe").isSome()
        var abi: Option<Abi> = None
        if input.eatWord("extern").isSome() {
            var name: Option<LitStr> = None
            if let Some(TokenTree.Literal(_)) = input.peekTree() {
                name = Some(input.parse<LitStr>()?)
            }
            abi = Some(Abi { name })
        }
        input.expectWord("func")?
        let ident = input.parse<Ident>()?
        var generics = Generics.parseParams(input)?
        let group = input.expectGroup(Delimiter.Parenthesis)?
        var args = ParseBuffer.ofGroup(&group)
        var inputs = Vec.new()
        var variadic = false
        while !args.isEmpty() {
            if args.eatPunct("...").isSome() {
                variadic = true
                break
            }
            inputs.push(args.parse<FnArg>()?)
            if args.eatPunct(",").isNone() {
                break
            }
        }
        args.expectEnd()?
        let output = parseReturnType(input)?
        generics.parseWhereClause(input)?
        Ok(Signature { constness, asyncness, unsafety, abi, ident, generics, inputs, variadic, output })
    }
}

@cfg(feature = "full")
implement Parse for FnArg {
    func parse(input: &mut ParseBuffer) -> Result<FnArg> {
        let attrs = Attribute.parseOuter(input)?
        // `&self`, `&a mut self`, `mut self`, `self`, `self: T`
        let span = input.span()
        var k: uint = 0
        var reference: Option<Option<Lifetime>> = None
        if input.peekPunct("&") {
            k = 1
            if let Some(TokenTree.Ident(i)) = input.peekNth(1) {
                if i.name() != "self" && i.name() != "mut" && isLifetimeName(i.name()) {
                    k = 2
                }
            }
        }
        if input.peekWordAt(k, "mut") {
            k += 1
        }
        if input.peekWordAt(k, "self") && !input.peekPunctAt(k + 1, ".") {
            if input.eatPunct("&").isSome() {
                var lifetime: Option<Lifetime> = None
                if !input.peekWord("self") && !input.peekWord("mut") {
                    lifetime = Some(input.parse<Lifetime>()?)
                }
                reference = Some(lifetime)
            }
            let mutable = input.eatWord("mut").isSome()
            input.expectWord("self")?
            var explicitTy: Option<Type> = None
            if input.eatPunct(":").isSome() {
                explicitTy = Some(input.parse<Type>()?)
            }
            return Ok(FnArg.Receiver(Receiver { attrs, reference, mutable, explicitTy, span }))
        }
        let pat = parsePatUntil(input, ":")?
        input.expectPunct(":")?
        let ty = input.parse<Type>()?
        Ok(FnArg.Typed(PatType { attrs, pat, ty }))
    }
}

/// A pattern: the tokens up to `stop` (or `=`) outside any group.
@cfg(feature = "full")
func parsePatUntil(input: &mut ParseBuffer, stop: &string) -> Result<Pat> {
    var tokens = TokenStream.new()
    while !input.isEmpty() {
        if input.peekPunct(stop) && !input.peekPunct("::") {
            break
        }
        if (input.peekPunct("=") && !input.peekPunct("==") && !input.peekPunct("=>")) || input.peekPunct(",") || (!tokens.isEmpty() && input.atStatementEnd()) {
            break
        }
        tokens.push(input.next().unwrap())
    }
    if tokens.isEmpty() {
        return Err(input.expected("a pattern"))
    }
    var p = ParseBuffer.new(tokens.clone())
    if p.peekWord("_") {
        let span = p.span()
        p.next()
        if p.isEmpty() {
            return Ok(Pat.Wild(span))
        }
    }
    var p = ParseBuffer.new(tokens.clone())
    let byRef = p.eatWord("ref").isSome()
    let mutable = p.eatWord("mut").isSome()
    if p.peekIdent() && !p.peekWord("_") {
        let ident = p.parseAnyIdent()?
        // A lone name not starting with a capital is a binding, as in Rust.
        if p.isEmpty() {
            return Ok(Pat.Ident(PatIdent { byRef, mutable, ident }))
        }
    }
    Ok(Pat.Verbatim(tokens))
}

@cfg(feature = "full")
implement Parse for Block {
    func parse(input: &mut ParseBuffer) -> Result<Block> {
        let group = input.expectGroup(Delimiter.Brace)?
        var inner = ParseBuffer.ofGroup(&group)
        let stmts = Block.parseWithin(&mut inner)?
        Ok(Block { stmts, span: group.span() })
    }
}

@cfg(feature = "full")
implement Block {
    /// The statements in a block's braces (`Block::parse_within`).
    public func parseWithin(input: &mut ParseBuffer) -> Result<Vec<Stmt>> {
        var stmts = Vec.new()
        while !input.isEmpty() {
            if input.eatPunct(";").isSome() {
                continue
            }
            stmts.push(input.parse<Stmt>()?)
        }
        Ok(stmts)
    }
}

@cfg(feature = "full")
implement Parse for Stmt {
    func parse(input: &mut ParseBuffer) -> Result<Stmt> {
        // `let` and `var`, with attributes.
        var look = input.fork()
        let attrs = Attribute.parseOuter(&mut look)?
        if look.peekWord("let") || look.peekWord("var") {
            input.advanceTo(&look)
            let isVar = input.eatWord("var").isSome()
            if !isVar {
                input.expectWord("let")?
            }
            let pat = parsePatUntil(input, ":")?
            var ty: Option<Type> = None
            if input.eatPunct(":").isSome() {
                ty = Some(input.parse<Type>()?)
            }
            var init: Option<LocalInit> = None
            if input.peekPunct("=") && !input.peekPunct("==") {
                input.next()
                var expr = TokenStream.new()
                var diverge: Option<Expr> = None
                while !input.isEmpty() && !input.peekPunct(";") {
                    if !expr.isEmpty() && input.atStatementEnd() {
                        break
                    }
                    // `let Some(x) = v else { return }`
                    if input.peekWord("else") && input.peekGroupAt(1, Delimiter.Brace) && !input.peekNth(2).isSomeAnd(func(t) { !t.startsLine() }) {
                        input.next()
                        diverge = Some(Expr.Verbatim(TokenStream.from(input.next().unwrap())))
                        break
                    }
                    expr.push(input.next().unwrap())
                }
                init = Some(LocalInit { expr: reparseExpr(Expr.Verbatim(expr)), diverge })
            }
            let _ = input.eatPunct(";")
            return Ok(Stmt.Local(Local { attrs, isVar, pat, ty, init }))
        }
        if startsItem(&look) {
            return Ok(Stmt.Item(input.parse<Item>()?))
        }
        let tokens = restOfStatement(input)
        if tokens.isEmpty() {
            return Err(input.expected("a statement"))
        }
        let semi = input.eatPunct(";").isSome()
        Ok(Stmt.Expr(reparseExpr(Expr.Verbatim(tokens)), semi))
    }
}

@cfg(feature = "full")
func parseImpl(input: &mut ParseBuffer, attrs: Vec<Attribute>) -> Result<ItemImpl> {
    let unsafety = input.eatWord("unsafe").isSome()
    input.expectWord("implement")?
    // `implement<T>`: generics directly after the keyword.
    var generics = if input.peekPunct("<") { Generics.parseParams(input)? } else { Generics.new() }
    let negative = input.eatPunct("!").isSome()
    let first = input.parse<Type>()?
    var trait_: Option<(bool, Path)> = None
    var selfTy = first.clone()
    if input.eatWord("for").isSome() {
        let path = match first {
            Type.Path(p) => p.path
            _ => return Err(input.error("expected a trait before `for`"))
        }
        trait_ = Some((negative, path))
        selfTy = input.parse<Type>()?
    }
    generics.parseWhereClause(input)?
    let group = input.expectGroup(Delimiter.Brace)?
    var inner = ParseBuffer.ofGroup(&group)
    var items = Vec.new()
    while !inner.isEmpty() {
        if inner.eatPunct(";").isSome() {
            continue
        }
        items.push(inner.parse<ImplItem>()?)
    }
    Ok(ItemImpl { attrs, unsafety, generics, trait_, selfTy: Box.new(selfTy), items })
}

@cfg(feature = "full")
implement Parse for ImplItem {
    func parse(input: &mut ParseBuffer) -> Result<ImplItem> {
        let start = input.fork()
        let attrs = Attribute.parseOuter(input)?
        let vis = input.parse<Visibility>()?
        let item = if peekSignature(input) {
            let sig = input.parse<Signature>()?
            let block = input.parse<Block>()?
            ImplItem.Fn(ImplItemFn { attrs, vis, sig, block })
        } else if input.eatWord("type").isSome() {
            let ident = input.parse<Ident>()?
            var generics = Generics.parseParams(input)?
            generics.parseWhereClause(input)?
            input.expectPunct("=")?
            let ty = input.parse<Type>()?
            ImplItem.Type(ImplItemType { attrs, vis, ident, generics, ty })
        } else if input.eatWord("const").isSome() {
            let ident = input.parse<Ident>()?
            input.expectPunct(":")?
            let ty = input.parse<Type>()?
            input.expectPunct("=")?
            let expr = reparseExpr(Expr.Verbatim(restOfStatement(input)))
            ImplItem.Const(ImplItemConst { attrs, vis, ident, ty, expr })
        } else {
            ImplItem.Verbatim(itemTokens(input, &start))
        }
        endItem(input)?
        Ok(item)
    }
}

@cfg(feature = "full")
func parseTrait(input: &mut ParseBuffer, attrs: Vec<Attribute>, vis: Visibility) -> Result<ItemTrait> {
    let unsafety = input.eatWord("unsafe").isSome()
    input.expectWord("trait")?
    let ident = input.parse<Ident>()?
    var generics = Generics.parseParams(input)?
    var supertraits = Vec.new()
    if input.eatPunct(":").isSome() {
        supertraits = parseBounds(input)?
    }
    generics.parseWhereClause(input)?
    let group = input.expectGroup(Delimiter.Brace)?
    var inner = ParseBuffer.ofGroup(&group)
    var items = Vec.new()
    while !inner.isEmpty() {
        if inner.eatPunct(";").isSome() {
            continue
        }
        items.push(inner.parse<TraitItem>()?)
    }
    Ok(ItemTrait { attrs, vis, unsafety, ident, generics, supertraits, items })
}

@cfg(feature = "full")
implement Parse for TraitItem {
    func parse(input: &mut ParseBuffer) -> Result<TraitItem> {
        let start = input.fork()
        let attrs = Attribute.parseOuter(input)?
        let item = if peekSignature(input) {
            let sig = input.parse<Signature>()?
            var default: Option<Block> = None
            if input.peekGroup(Delimiter.Brace) {
                default = Some(input.parse<Block>()?)
            }
            TraitItem.Fn(TraitItemFn { attrs, sig, default })
        } else if input.eatWord("type").isSome() {
            let ident = input.parse<Ident>()?
            var generics = Generics.parseParams(input)?
            var bounds = Vec.new()
            if input.eatPunct(":").isSome() {
                bounds = parseBounds(input)?
            }
            generics.parseWhereClause(input)?
            var default: Option<Type> = None
            if input.eatPunct("=").isSome() {
                default = Some(input.parse<Type>()?)
            }
            TraitItem.Type(TraitItemType { attrs, ident, generics, bounds, default })
        } else if input.eatWord("const").isSome() {
            let ident = input.parse<Ident>()?
            input.expectPunct(":")?
            let ty = input.parse<Type>()?
            var default: Option<Expr> = None
            if input.eatPunct("=").isSome() {
                default = Some(reparseExpr(Expr.Verbatim(restOfStatement(input))))
            }
            TraitItem.Const(TraitItemConst { attrs, ident, ty, default })
        } else {
            TraitItem.Verbatim(itemTokens(input, &start))
        }
        endItem(input)?
        Ok(item)
    }
}

@cfg(feature = "full")
func parseImport(input: &mut ParseBuffer, attrs: Vec<Attribute>, vis: Visibility) -> Result<ItemImport> {
    if let Some(TokenTree.Literal(_)) = input.peekTree() {
        let from = input.parse<LitStr>()?
        return Ok(ItemImport { attrs, vis, names: ImportNames.Package, from })
    }
    let names = if input.peekGroup(Delimiter.Brace) {
        let group = input.expectGroup(Delimiter.Brace)?
        var inner = ParseBuffer.ofGroup(&group)
        var list = Vec.new()
        while !inner.isEmpty() {
            let ident = inner.parseAnyIdent()?
            var rename: Option<Ident> = None
            if inner.eatWord("as").isSome() {
                rename = Some(inner.parseAnyIdent()?)
            }
            list.push(ImportName { ident, rename })
            if !inner.isEmpty() && !inner.eatSeparator() {
                return Err(inner.expected("`,`"))
            }
        }
        ImportNames.Names(list)
    } else {
        ImportNames.Alias(input.parse<Ident>()?)
    }
    input.expectWord("from")?
    let from = input.parse<LitStr>()?
    Ok(ItemImport { attrs, vis, names, from })
}

// ---------------------------------------------------------------------------
// Printing
// ---------------------------------------------------------------------------

/// Appends `attrs`, each on its own line.
@cfg(feature = "full")
func pushAttrs(tokens: &mut TokenStream, attrs: &[Attribute]) {
    for a in attrs {
        a.toTokens(tokens)
    }
}

@cfg(feature = "full")
implement ToTokens for File {
    func toTokens(&self, tokens: &mut TokenStream) {
        pushAttrs(tokens, self.attrs.asSlice())
        if let Some(p) = &self.packageName {
            var s = TokenStream.new()
            pushWord(&mut s, "package", p.span())
            p.toTokens(&mut s)
            tokens.append(onNewLine(s))
        }
        for item in self.items.iter() {
            item.toTokens(tokens)
        }
    }
}

@cfg(feature = "full")
implement ToTokens for Item {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            Item.Const(c) => {
                pushAttrs(tokens, c.attrs.asSlice())
                var s = c.vis.toTokenStream()
                pushWord(&mut s, "const", span)
                c.ident.toTokens(&mut s)
                c.generics.toTokens(&mut s)
                pushPunct(&mut s, ":", span)
                c.ty.toTokens(&mut s)
                pushPunct(&mut s, "=", span)
                c.expr.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            Item.Static(c) => {
                pushAttrs(tokens, c.attrs.asSlice())
                var s = c.vis.toTokenStream()
                pushWord(&mut s, "static", span)
                if c.mutable {
                    pushWord(&mut s, "mut", span)
                }
                c.ident.toTokens(&mut s)
                pushPunct(&mut s, ":", span)
                c.ty.toTokens(&mut s)
                pushPunct(&mut s, "=", span)
                c.expr.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            Item.Enum(e) => {
                let d = DeriveInput { attrs: e.attrs.clone(), vis: e.vis.clone(), ident: e.ident.clone(), generics: e.generics.clone(), data: Data.Enum(DataEnum { enumToken: span, variants: e.variants.clone() }) }
                d.toTokens(tokens)
            }
            Item.Struct(st) => {
                let d = DeriveInput { attrs: st.attrs.clone(), vis: st.vis.clone(), ident: st.ident.clone(), generics: st.generics.clone(), data: Data.Struct(DataStruct { structToken: span, isClass: st.isClass, fields: st.fields.clone() }) }
                d.toTokens(tokens)
            }
            Item.Union(u) => {
                let d = DeriveInput { attrs: u.attrs.clone(), vis: u.vis.clone(), ident: u.ident.clone(), generics: u.generics.clone(), data: Data.Union(DataUnion { unionToken: span, fields: u.fields.clone() }) }
                d.toTokens(tokens)
            }
            Item.Fn(f) => {
                pushAttrs(tokens, f.attrs.asSlice())
                var s = f.vis.toTokenStream()
                f.sig.toTokens(&mut s)
                f.block.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            Item.Impl(i) => i.toTokens(tokens)
            Item.Import(i) => {
                pushAttrs(tokens, i.attrs.asSlice())
                var s = i.vis.toTokenStream()
                pushWord(&mut s, "import", span)
                match &i.names {
                    ImportNames.Package => {}
                    ImportNames.Alias(a) => {
                        a.toTokens(&mut s)
                        pushWord(&mut s, "from", span)
                    }
                    ImportNames.Names(names) => {
                        var inner = TokenStream.new()
                        var first = true
                        for n in names.iter() {
                            if !first {
                                pushPunct(&mut inner, ",", span)
                            }
                            first = false
                            n.ident.toTokens(&mut inner)
                            if let Some(r) = &n.rename {
                                pushWord(&mut inner, "as", span)
                                r.toTokens(&mut inner)
                            }
                        }
                        pushGroup(&mut s, Delimiter.Brace, inner, span)
                        pushWord(&mut s, "from", span)
                    }
                }
                i.from.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            Item.Trait(t) => t.toTokens(tokens)
            Item.Type(t) => {
                pushAttrs(tokens, t.attrs.asSlice())
                var s = t.vis.toTokenStream()
                pushWord(&mut s, "type", span)
                t.ident.toTokens(&mut s)
                t.generics.toTokens(&mut s)
                t.generics.whereClause.toTokens(&mut s)
                pushPunct(&mut s, "=", span)
                t.ty.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            Item.ForeignMod(t) => tokens.append(onNewLine(t.clone()))
            Item.Macro(t) => tokens.append(onNewLine(t.clone()))
            Item.Verbatim(t) => tokens.append(onNewLine(t.clone()))
        }
    }
}

@cfg(feature = "full")
implement ToTokens for Signature {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = self.ident.span()
        if self.constness {
            pushWord(tokens, "const", span)
        }
        if self.asyncness {
            pushWord(tokens, "async", span)
        }
        if self.unsafety {
            pushWord(tokens, "unsafe", span)
        }
        if let Some(abi) = &self.abi {
            pushWord(tokens, "extern", span)
            abi.name.toTokens(tokens)
        }
        pushWord(tokens, "func", span)
        self.ident.toTokens(tokens)
        self.generics.toTokens(tokens)
        var args = TokenStream.new()
        pushCommaList(&mut args, self.inputs.asSlice(), span)
        if self.variadic {
            if !self.inputs.isEmpty() {
                pushPunct(&mut args, ",", span)
            }
            pushPunct(&mut args, "...", span)
        }
        pushGroup(tokens, Delimiter.Parenthesis, args, span)
        self.output.toTokens(tokens)
        self.generics.whereClause.toTokens(tokens)
    }
}

@cfg(feature = "full")
implement ToTokens for FnArg {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            FnArg.Receiver(r) => {
                for a in r.attrs.iter() {
                    var s = a.toTokenStream()
                    s.setStartsLine(false)
                    tokens.append(s)
                }
                if let Some(lifetime) = &r.reference {
                    pushPunct(tokens, "&", r.span)
                    lifetime.toTokens(tokens)
                }
                if r.mutable {
                    pushWord(tokens, "mut", r.span)
                }
                pushWord(tokens, "self", r.span)
                if let Some(t) = &r.explicitTy {
                    pushPunct(tokens, ":", r.span)
                    t.toTokens(tokens)
                }
            }
            FnArg.Typed(p) => {
                for a in p.attrs.iter() {
                    var s = a.toTokenStream()
                    s.setStartsLine(false)
                    tokens.append(s)
                }
                p.pat.toTokens(tokens)
                pushPunct(tokens, ":", Span.callSite())
                p.ty.toTokens(tokens)
            }
        }
    }
}

@cfg(feature = "full")
implement ToTokens for Pat {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Pat.Ident(p) => {
                if p.byRef {
                    pushWord(tokens, "ref", p.ident.span())
                }
                if p.mutable {
                    pushWord(tokens, "mut", p.ident.span())
                }
                p.ident.toTokens(tokens)
            }
            Pat.Wild(s) => pushWord(tokens, "_", *s)
            Pat.Verbatim(t) => t.toTokens(tokens)
        }
    }
}

@cfg(feature = "full")
implement ToTokens for Block {
    func toTokens(&self, tokens: &mut TokenStream) {
        var inner = TokenStream.new()
        for s in self.stmts.iter() {
            inner.append(onNewLine(s.toTokenStream()))
        }
        pushGroup(tokens, Delimiter.Brace, inner, self.span)
    }
}

@cfg(feature = "full")
implement ToTokens for Stmt {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            Stmt.Local(l) => {
                pushAttrs(tokens, l.attrs.asSlice())
                var s = TokenStream.new()
                pushWord(&mut s, if l.isVar { "var" } else { "let" }, span)
                l.pat.toTokens(&mut s)
                if let Some(t) = &l.ty {
                    pushPunct(&mut s, ":", span)
                    t.toTokens(&mut s)
                }
                if let Some(init) = &l.init {
                    pushPunct(&mut s, "=", span)
                    init.expr.toTokens(&mut s)
                    if let Some(d) = &init.diverge {
                        pushWord(&mut s, "else", span)
                        d.toTokens(&mut s)
                    }
                }
                tokens.append(onNewLine(s))
            }
            Stmt.Item(i) => i.toTokens(tokens)
            Stmt.Expr(e, semi) => {
                var s = e.toTokenStream()
                if *semi {
                    pushPunct(&mut s, ";", span)
                }
                tokens.append(onNewLine(s))
            }
        }
    }
}

@cfg(feature = "full")
implement ToTokens for ItemImpl {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        pushAttrs(tokens, self.attrs.asSlice())
        var s = TokenStream.new()
        if self.unsafety {
            pushWord(&mut s, "unsafe", span)
        }
        pushWord(&mut s, "implement", span)
        self.generics.toTokens(&mut s)
        if let Some((negative, path)) = &self.trait_ {
            if *negative {
                pushPunct(&mut s, "!", span)
            }
            path.toTokens(&mut s)
            pushWord(&mut s, "for", span)
        }
        self.selfTy.toTokens(&mut s)
        self.generics.whereClause.toTokens(&mut s)
        var inner = TokenStream.new()
        for item in self.items.iter() {
            item.toTokens(&mut inner)
        }
        pushGroup(&mut s, Delimiter.Brace, inner, span)
        tokens.append(onNewLine(s))
    }
}

@cfg(feature = "full")
implement ToTokens for ImplItem {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            ImplItem.Fn(f) => {
                pushAttrs(tokens, f.attrs.asSlice())
                var s = f.vis.toTokenStream()
                f.sig.toTokens(&mut s)
                f.block.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            ImplItem.Type(t) => {
                pushAttrs(tokens, t.attrs.asSlice())
                var s = t.vis.toTokenStream()
                pushWord(&mut s, "type", span)
                t.ident.toTokens(&mut s)
                t.generics.toTokens(&mut s)
                pushPunct(&mut s, "=", span)
                t.ty.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            ImplItem.Const(c) => {
                pushAttrs(tokens, c.attrs.asSlice())
                var s = c.vis.toTokenStream()
                pushWord(&mut s, "const", span)
                c.ident.toTokens(&mut s)
                pushPunct(&mut s, ":", span)
                c.ty.toTokens(&mut s)
                pushPunct(&mut s, "=", span)
                c.expr.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            ImplItem.Verbatim(t) => tokens.append(onNewLine(t.clone()))
        }
    }
}

@cfg(feature = "full")
implement ToTokens for ItemTrait {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = self.ident.span()
        pushAttrs(tokens, self.attrs.asSlice())
        var s = self.vis.toTokenStream()
        if self.unsafety {
            pushWord(&mut s, "unsafe", span)
        }
        pushWord(&mut s, "trait", span)
        self.ident.toTokens(&mut s)
        self.generics.toTokens(&mut s)
        if !self.supertraits.isEmpty() {
            pushPunct(&mut s, ":", span)
            pushBounds(&mut s, self.supertraits.asSlice())
        }
        self.generics.whereClause.toTokens(&mut s)
        var inner = TokenStream.new()
        for item in self.items.iter() {
            item.toTokens(&mut inner)
        }
        pushGroup(&mut s, Delimiter.Brace, inner, span)
        tokens.append(onNewLine(s))
    }
}

@cfg(feature = "full")
implement ToTokens for TraitItem {
    func toTokens(&self, tokens: &mut TokenStream) {
        let span = Span.callSite()
        match self {
            TraitItem.Fn(f) => {
                pushAttrs(tokens, f.attrs.asSlice())
                var s = f.sig.toTokenStream()
                f.default.toTokens(&mut s)
                tokens.append(onNewLine(s))
            }
            TraitItem.Type(t) => {
                pushAttrs(tokens, t.attrs.asSlice())
                var s = TokenStream.new()
                pushWord(&mut s, "type", span)
                t.ident.toTokens(&mut s)
                t.generics.toTokens(&mut s)
                if !t.bounds.isEmpty() {
                    pushPunct(&mut s, ":", span)
                    pushBounds(&mut s, t.bounds.asSlice())
                }
                t.generics.whereClause.toTokens(&mut s)
                if let Some(d) = &t.default {
                    pushPunct(&mut s, "=", span)
                    d.toTokens(&mut s)
                }
                tokens.append(onNewLine(s))
            }
            TraitItem.Const(c) => {
                pushAttrs(tokens, c.attrs.asSlice())
                var s = TokenStream.new()
                pushWord(&mut s, "const", span)
                c.ident.toTokens(&mut s)
                pushPunct(&mut s, ":", span)
                c.ty.toTokens(&mut s)
                if let Some(d) = &c.default {
                    pushPunct(&mut s, "=", span)
                    d.toTokens(&mut s)
                }
                tokens.append(onNewLine(s))
            }
            TraitItem.Verbatim(t) => tokens.append(onNewLine(t.clone()))
        }
    }
}

// Each kind of item parses on its own too, as in `syn`.

/// Parses an item, which must be a `want`.
@cfg(feature = "full")
func parseItemKind(input: &mut ParseBuffer, want: &string) -> Result<Item> {
    let span = input.span()
    let item = input.parse<Item>()?
    let ok = match &item {
        Item.Fn(_) => want == "func"
        Item.Impl(_) => want == "implement"
        Item.Trait(_) => want == "trait"
        Item.Struct(_) => want == "struct"
        Item.Enum(_) => want == "enum"
        Item.Import(_) => want == "import"
        _ => false
    }
    if !ok {
        return Err(Error.new(span, format("expected `{want}`").asStr()))
    }
    Ok(item)
}

@cfg(feature = "full")
implement Parse for ItemFn {
    func parse(input: &mut ParseBuffer) -> Result<ItemFn> {
        match parseItemKind(input, "func")? {
            Item.Fn(f) => Ok(f)
            _ => unreachable()
        }
    }
}

@cfg(feature = "full")
implement ToTokens for ItemFn {
    func toTokens(&self, tokens: &mut TokenStream) { Item.Fn(self.clone()).toTokens(tokens) }
}

@cfg(feature = "full")
implement Parse for ItemImpl {
    func parse(input: &mut ParseBuffer) -> Result<ItemImpl> {
        match parseItemKind(input, "implement")? {
            Item.Impl(i) => Ok(i)
            _ => unreachable()
        }
    }
}

@cfg(feature = "full")
implement Parse for ItemTrait {
    func parse(input: &mut ParseBuffer) -> Result<ItemTrait> {
        match parseItemKind(input, "trait")? {
            Item.Trait(t) => Ok(t)
            _ => unreachable()
        }
    }
}

@cfg(feature = "full")
implement Parse for ItemStruct {
    func parse(input: &mut ParseBuffer) -> Result<ItemStruct> {
        match parseItemKind(input, "struct")? {
            Item.Struct(s) => Ok(s)
            _ => unreachable()
        }
    }
}

@cfg(feature = "full")
implement ToTokens for ItemStruct {
    func toTokens(&self, tokens: &mut TokenStream) { Item.Struct(self.clone()).toTokens(tokens) }
}

@cfg(feature = "full")
implement Parse for ItemEnum {
    func parse(input: &mut ParseBuffer) -> Result<ItemEnum> {
        match parseItemKind(input, "enum")? {
            Item.Enum(e) => Ok(e)
            _ => unreachable()
        }
    }
}

@cfg(feature = "full")
implement ToTokens for ItemEnum {
    func toTokens(&self, tokens: &mut TokenStream) { Item.Enum(self.clone()).toTokens(tokens) }
}
