// Items, with the `full` feature: `vertex test --features full`.
package syntax_tests

import { ToTokens, TokenStream } from "macros"
@cfg(feature = "full")
import { Parse, parseStr, Item, ItemFn, ItemImpl, ItemTrait, File, FnArg, Pat, Stmt, Expr, ImplItem, TraitItem, ImportNames, Block, Signature, Type } from "syntax"

@cfg(feature = "full")
func reprinted<T: Parse + ToTokens>(text: &string) {
    let first: T = match parseStr(text) {
        Ok(v) => v
        Err(e) => panic("`{}` didn't parse: {}", text, e)
    }
    let printed = first.toTokenStream().toString()
    let again: T = match parseStr(printed.asStr()) {
        Ok(v) => v
        Err(e) => panic("`{}`, printed from `{}`, didn't parse: {}", printed, text, e)
    }
    assertEq(again.toTokenStream().toString(), printed)
}

@cfg(feature = "full")
@test
func functions() {
    let text = "@inline\npublic async func fetch<a, T: Clone>(&a mut self, url: &string, mut count: int32, _: bool, (x, y): (int32, int32)) -> Result<T> where T: Default {\n    let n = 1\n    var total: int32 = n\n        + 2\n    let Some(v) = maybe() else { return }\n    items\n        .iter()\n        .count()\n    *p = 3\n    func helper() {}\n    total; total\n}"
    let f: ItemFn = parseStr(text).unwrap()
    assertEq(f.attrs.len(), 1)
    assert(f.sig.asyncness)
    assertEq(f.sig.ident.toString(), "fetch")
    assertEq(f.sig.generics.params.len(), 2)
    assertEq(f.sig.inputs.len(), 5)
    match &f.sig.inputs[0] {
        FnArg.Receiver(r) => {
            assert(r.mutable)
            assertEq(r.reference.clone().unwrap().unwrap().ident.toString(), "a")
        }
        _ => panic("not a receiver")
    }
    match &f.sig.inputs[2] {
        FnArg.Typed(p) => match &p.pat {
            Pat.Ident(i) => {
                assert(i.mutable)
                assertEq(i.ident.toString(), "count")
            }
            _ => panic("not a name")
        }
        _ => panic("not typed")
    }
    match &f.sig.inputs[3] {
        FnArg.Typed(p) => match &p.pat {
            Pat.Wild(_) => {}
            _ => panic("not `_`")
        }
        _ => panic("not typed")
    }
    match &f.sig.inputs[4] {
        FnArg.Typed(p) => match &p.pat {
            Pat.Verbatim(_) => {}
            _ => panic("not a tuple pattern")
        }
        _ => panic("not typed")
    }
    assert(f.sig.generics.whereClause.isSome())
    let kinds: Vec<String> = f.block.stmts.iter().map(func(s) {
        match s {
            Stmt.Local(l) => if l.isVar { "var".toString() } else { "let".toString() }
            Stmt.Item(_) => "item".toString()
            Stmt.Expr(_, semi) => if *semi { "expr;".toString() } else { "expr".toString() }
        }
    }).collect()
    assertEq(kinds, vec["let", "var", "let", "expr", "expr", "item", "expr;", "expr"])
    match &f.block.stmts[2] {
        Stmt.Local(l) => assert(l.init.asRef().unwrap().diverge.isSome())
        _ => panic("not a let")
    }
    match &f.block.stmts[3] {
        Stmt.Expr(Expr.Verbatim(t), _) => assertEq(t.toString(), "items\n. iter ()\n. count ()")
        _ => panic("not a chain")
    }
    reprinted<ItemFn>(text)
}

@cfg(feature = "full")
@test
func implementBlocks() {
    let text = "implement<T: Clone> fmt.Display for Wrapper<T> where T: Debug {\n    type Item = T\n    const N: uint = 3\n    func fmt(&self, f: &mut fmt.Formatter) -> fmt.Result {\n        write(f, \"{}\", self.0)\n    }\n}"
    let i: ItemImpl = parseStr(text).unwrap()
    let (negative, path) = i.trait_.clone().unwrap()
    assert(!negative)
    assertEq(path.toText(), "fmt.Display")
    assertEq(flatType(&i.selfTy), "Wrapper < T >")
    assertEq(i.items.len(), 3)
    match &i.items[2] {
        ImplItem.Fn(f) => assertEq(f.sig.ident.toString(), "fmt")
        _ => panic("not a func")
    }
    reprinted<ItemImpl>(text)
    let inherent: ItemImpl = parseStr("implement Point {\n    public func new() -> Point { Point {} }\n}").unwrap()
    assert(inherent.trait_.isNone())
}

@cfg(feature = "full")
func flatType(t: &Type) -> String { t.toTokenStream().toString() }

@cfg(feature = "full")
@test
func traits() {
    let text = "public trait Shape: Clone + Send {\n    type Unit: Copy = float64\n    const SIDES: uint\n    func area(&self) -> float64\n    func name(&self) -> String { \"shape\".toString() }\n}"
    let t: ItemTrait = parseStr(text).unwrap()
    assertEq(t.supertraits.len(), 2)
    assertEq(t.items.len(), 4)
    match &t.items[2] {
        TraitItem.Fn(f) => assert(f.default.isNone())
        _ => panic("not a func")
    }
    match &t.items[3] {
        TraitItem.Fn(f) => assert(f.default.isSome())
        _ => panic("not a func")
    }
    reprinted<ItemTrait>(text)
}

@cfg(feature = "full")
@test
func files() {
    let text = "package demo\n\nimport \"fmt\"\nimport { A, B as C } from \"x/y\"\nimport bridge from \"macros/bridge\"\n\n@derive(Debug)\nstruct P { x: int32 }\nenum E { A, B }\ntype Alias<T> = Vec<T>\npublic const N: uint = 3\nstatic mut COUNT: int32 = 0\nunsafe extern \"C\" {\n    func puts(s: *const uint8) -> int32\n}\nmacroRules(x)\nfunc main() {}\n"
    let f: File = parseStr(text).unwrap()
    assertEq(f.packageName.unwrap().toString(), "demo")
    let kinds: Vec<String> = f.items.iter().map(func(i) {
        match i {
            Item.Import(im) => match &im.names {
                ImportNames.Package => "import".toString()
                ImportNames.Alias(_) => "importAs".toString()
                ImportNames.Names(n) => format("import{}", n.len())
            }
            Item.Struct(_) => "struct".toString()
            Item.Enum(_) => "enum".toString()
            Item.Type(_) => "type".toString()
            Item.Const(_) => "const".toString()
            Item.Static(_) => "static".toString()
            Item.ForeignMod(_) => "extern".toString()
            Item.Macro(_) => "macro".toString()
            Item.Fn(_) => "func".toString()
            _ => "other".toString()
        }
    }).collect()
    assertEq(kinds, vec["import", "import2", "importAs", "struct", "enum", "type", "const", "static", "extern", "macro", "func"])
    reprinted<File>(text)
}

@cfg(feature = "full")
@test
func itemErrors() {
    match parseStr<ItemFn>("func f(x) {}") {
        Ok(_) => panic("should fail")
        Err(e) => assertEq(e.toString(), "expected `:`")
    }
    match parseStr<File>("struct A {} struct B {}") {
        Ok(_) => panic("should fail")
        Err(e) => assertEq(e.toString(), "expected a line break, found `struct`")
    }
}
