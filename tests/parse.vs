// Parsing and printing back.
package syntax_tests

import { Delimiter, Span, ToTokens, TokenStream, TokenTree } from "macros"
import { Parse, parseStr, DeriveInput, Data, Fields, Type, Path, Generics, Lit, LitStr, Meta, Attribute, Expr, Visibility, WhereClause, Error } from "syntax"

/// Parses `text` as a `T` and prints it back.
func roundTrip<T: Parse + ToTokens>(text: &string) -> Vec<String> {
    match parseStr<T>(text) {
        Ok(v) => flat(v.toTokenStream())
        Err(e) => panic("`{}` didn't parse: {}", text, e)
    }
}

/// `text`'s tokens, without their spacing, to compare printed tokens with.
func tokens(text: &string) -> Vec<String> {
    let t: TokenStream = text.parse().unwrap()
    flat(t)
}

/// Each token as text, groups as their delimiters around their insides.
func flat(t: TokenStream) -> Vec<String> {
    var out = Vec.new()
    for tree in t {
        match tree {
            TokenTree.Group(g) => {
                let (open, close) = match g.delimiter() {
                    Delimiter.Parenthesis => ("(", ")")
                    Delimiter.Brace => ("{", "}")
                    Delimiter.Bracket => ("[", "]")
                    Delimiter.None => ("", "")
                }
                out.push(open.toString())
                out.extend(flat(g.stream()))
                out.push(close.toString())
            }
            TokenTree.Punct(p) => out.push(p.asChar().toString())
            other => out.push(other.toString())
        }
    }
    out
}

func errorOf<T: Parse>(text: &string) -> String {
    match parseStr<T>(text) {
        Ok(_) => panic("`{}` should have failed", text)
        Err(e) => e.toString()
    }
}

@test
func types() {
    assertEq(roundTrip<Type>("int32"), tokens("int32"))
    assertEq(roundTrip<Type>("&a mut Vec<T>"), tokens("&a mut Vec<T>"))
    assertEq(roundTrip<Type>("&mut T"), tokens("&mut T"))
    assertEq(roundTrip<Type>("&static string"), tokens("&static string"))
    assertEq(roundTrip<Type>("&a.b.C"), tokens("&a.b.C"))
    assertEq(roundTrip<Type>("collections.SortedMap<String, Vec<(int32, bool)>>"), tokens("collections.SortedMap<String, Vec<(int32, bool)>>"))
    assertEq(roundTrip<Type>("[uint8; 4]"), tokens("[uint8; 4]"))
    assertEq(roundTrip<Type>("&[T]"), tokens("&[T]"))
    assertEq(roundTrip<Type>("(T,)"), tokens("(T,)"))
    assertEq(roundTrip<Type>("()"), tokens("()"))
    assertEq(roundTrip<Type>("func(int32, &string) -> bool"), tokens("func(int32, &string) -> bool"))
    assertEq(roundTrip<Type>("Box<dyn Fn(&T) -> U + Send + a>"), tokens("Box<dyn Fn(&T) -> U + Send + a>"))
    assertEq(roundTrip<Type>("*const uint8"), tokens("*const uint8"))
    assertEq(roundTrip<Type>("Self.Item"), tokens("Self.Item"))
    assertEq(roundTrip<Type>("Highlight<a>"), tokens("Highlight<a>"))
    assertEq(roundTrip<Type>("Iterator<Item = &a T>"), tokens("Iterator<Item = &a T>"))
    assertEq(roundTrip<Type>("Array<T, 3>"), tokens("Array<T, 3>"))
    assertEq(roundTrip<Type>("_"), tokens("_"))
    match parseStr<Type>("&a T").unwrap() {
        Type.Reference(r) => {
            assertEq(r.lifetime.unwrap().ident.toString(), "a")
            assert(!r.mutable)
        }
        _ => panic("not a reference")
    }
    // `&a` alone is a reference to the type `a`.
    match parseStr<Type>("&mut a").unwrap() {
        Type.Reference(r) => assert(r.lifetime.isNone())
        _ => panic("not a reference")
    }
}

@test
func paths() {
    let p: Path = parseStr("serial.de.Deserialize").unwrap()
    assertEq(p.segments.len(), 3)
    assertEq(p.toText(), "serial.de.Deserialize")
    assert(parseStr<Path>("Option").unwrap().isIdent("Option"))
    assert(!parseStr<Path>("Option<T>").unwrap().isIdent("Option"))
    assertEq(errorOf<Path>("struct"), "expected a path, found `struct`")
}

@test
func generics() {
    assertEq(roundTrip<Generics>("<a, b: a, T: Clone + a, U = int32, const N: uint>"), tokens("<a, b: a, T: Clone + a, U = int32, const N: uint>"))
    let g: Generics = parseStr("<a, T: Clone, const N: uint> where T: Debug, a: static").unwrap()
    assertEq(g.typeParams().len(), 1)
    assertEq(g.lifetimes().len(), 1)
    assertEq(g.constParams().len(), 1)
    let (implGenerics, tyGenerics, whereClause) = g.splitForImpl()
    assertEq(flat(implGenerics.toTokenStream()), tokens("<a, T: Clone, const N: uint>"))
    assertEq(flat(tyGenerics.toTokenStream()), tokens("<a, T, N>"))
    assertEq(flat(whereClause.toTokenStream()), tokens("where T: Debug, a: static"))
    assertEq(roundTrip<WhereClause>("where for<a> F: Fn(&a T), T: ?Sized"), tokens("where for<a> F: Fn(&a T), T: ?Sized"))
}

@test
func makeWhereClause() {
    var g: Generics = parseStr("<T>").unwrap()
    let pred = parseStr("T: serial.Serialize").unwrap()
    g.makeWhereClause().predicates.push(pred)
    let (_, _, whereClause) = g.splitForImpl()
    assertEq(flat(whereClause.toTokenStream()), tokens("where T: serial.Serialize"))
}

@test
func literals() {
    match parseStr<Lit>("\"a\\n\\\"b\\u{e9}\"").unwrap() {
        Lit.Str(s) => assertEq(s.value(), "a\n\"bé")
        _ => panic("not a string")
    }
    match parseStr<Lit>("r#\"raw \\n\"#").unwrap() {
        Lit.Str(s) => assertEq(s.value(), "raw \\n")
        _ => panic("not a string")
    }
    match parseStr<Lit>("0xff_u8").unwrap() {
        Lit.Int(n) => {
            assertEq(n.base10Digits(), "255")
            assertEq(n.suffix(), "u8")
            assertEq(n.base10Parse<uint8>().unwrap(), 255)
        }
        _ => panic("not an int")
    }
    match parseStr<Lit>("-12").unwrap() {
        Lit.Int(n) => assertEq(n.base10Parse<int32>().unwrap(), -12)
        _ => panic("not an int")
    }
    match parseStr<Lit>("1.5e3").unwrap() {
        Lit.Float(f) => assertEq(f.base10Parse<float64>().unwrap(), 1500.0)
        _ => panic("not a float")
    }
    match parseStr<Lit>("'x'").unwrap() {
        Lit.Char(c) => assertEq(c.value(), 'x')
        _ => panic("not a char")
    }
    match parseStr<Lit>("true").unwrap() {
        Lit.Bool(b) => assert(b.value)
        _ => panic("not a bool")
    }
    match parseStr<Lit>("b'a'").unwrap() {
        Lit.Byte(b) => assertEq(b.value(), 97)
        _ => panic("not a byte")
    }
    // A string literal holding a type, as in `@serial(bound = "T: Clone")`.
    let s: LitStr = parseStr("\"Vec<T>\"").unwrap()
    assertEq(flat(s.parse<Type>().unwrap().toTokenStream()), tokens("Vec<T>"))
    assertEq(roundTrip<Lit>("-3"), tokens("-3"))
}

@test
func attributes() {
    let s: DeriveInput = parseStr("@serial(rename = \"b\", default, with(module = \"x\"))\n@doc = \"Hi.\"\n@derive(Clone)\nstruct S").unwrap()
    assertEq(s.attrs.len(), 3)
    assertEq(s.attrs[1].docText().unwrap(), "Hi.")
    var seen = Vec.new()
    s.attrs[0].parseNestedMeta(func(meta) {
        if meta.path.isIdent("rename") {
            let v: LitStr = meta.value()?.parse()?
            seen.push(format("rename {}", v.value()))
        } else if meta.path.isIdent("default") {
            seen.push("default".toString())
        } else if meta.path.isIdent("with") {
            meta.parseNestedMeta(func(inner) {
                let v: LitStr = inner.value()?.parse()?
                seen.push(format("{} {}", inner.path.toText(), v.value()))
                Ok(())
            })?
        } else {
            return Err(meta.error("unknown"))
        }
        Ok(())
    }).unwrap()
    assertEq(seen, vec["rename b", "default", "module x"])

    // An unknown name is reported at it.
    let e = s.attrs[2].parseNestedMeta(func(meta) { Err(meta.error(format("unknown `{}`", meta.path.toText()).asStr())) }).unwrapErr()
    assertEq(e.toString(), "unknown `Clone`")
    // `= value` is required where asked for.
    let a: DeriveInput = parseStr("@serial(rename)\nstruct S").unwrap()
    let e = a.attrs[0].parseNestedMeta(func(meta) {
        let _: LitStr = meta.value()?.parse()?
        Ok(())
    }).unwrapErr()
    assertEq(e.toString(), "expected `=` after `rename`")
}

@test
func structs() {
    let text = "@derive(Debug)\npublic struct Point<T: Copy> where T: Default {\n    public x: T, y: T\n    @serial(skip)\n    internal z: Vec<T>\n}"
    let s: DeriveInput = parseStr(text).unwrap()
    assertEq(s.ident.toString(), "Point")
    match s.vis {
        Visibility.Public(_) => {}
        _ => panic("not public")
    }
    match &s.data {
        Data.Struct(d) => {
            assert(!d.isClass)
            match &d.fields {
                Fields.Named(f) => {
                    let names: Vec<String> = f.named.iter().map(func(f) { f.ident.asRef().unwrap().toString() }).collect()
                    assertEq(names, vec["x", "y", "z"])
                    assertEq(f.named[2].attrs.len(), 1)
                    match f.named[2].vis {
                        Visibility.Internal(_) => {}
                        _ => panic("not internal")
                    }
                }
                _ => panic("not named")
            }
        }
        _ => panic("not a struct")
    }
    assertEq(s.generics.whereClause.asRef().unwrap().predicates.len(), 1)
    // Printing it back parses to the same thing.
    let printed = s.toTokenStream().toString()
    let again: DeriveInput = parseStr(printed.asStr()).unwrap()
    assertEq(again.toTokenStream().toString(), printed)

    let t: DeriveInput = parseStr("struct Pair<a>(public &a string, int32)").unwrap()
    match &t.data {
        Data.Struct(d) => assertEq(d.fields.len(), 2)
        _ => panic("not a struct")
    }
    assertEq(flat(t.toTokenStream()), tokens("struct Pair<a>(public &a string, int32)"))
    let u: DeriveInput = parseStr("class Unit").unwrap()
    match &u.data {
        Data.Struct(d) => {
            assert(d.isClass)
            assert(d.fields.isEmpty())
        }
        _ => panic("not a struct")
    }
}

@test
func enums() {
    let text = "enum Shape<T> {\n    Circle(T)\n    Rect { w: T, h: T }\n    @serial(other)\n    Unknown\n    Empty = 7, Last\n}"
    let e: DeriveInput = parseStr(text).unwrap()
    match &e.data {
        Data.Enum(d) => {
            let names: Vec<String> = d.variants.iter().map(func(v) { v.ident.toString() }).collect()
            assertEq(names, vec["Circle", "Rect", "Unknown", "Empty", "Last"])
            assertEq(d.variants[0].fields.len(), 1)
            assertEq(d.variants[1].fields.len(), 2)
            assertEq(d.variants[2].attrs.len(), 1)
            assertEq(flat(d.variants[3].discriminant.toTokenStream()), tokens("7"))
            assert(d.variants[4].fields.isEmpty())
        }
        _ => panic("not an enum")
    }
    let printed = e.toTokenStream().toString()
    let again: DeriveInput = parseStr(printed.asStr()).unwrap()
    assertEq(again.toTokenStream().toString(), printed)
}

@test
func errors() {
    assertEq(errorOf<DeriveInput>("func f() {}"), "expected `struct`, `class`, `enum` or `union`, found `func`")
    assertEq(errorOf<DeriveInput>("struct S { a }"), "expected `:`")
    assertEq(errorOf<DeriveInput>("struct S { a: }"), "expected a type")
    assertEq(errorOf<Type>("int32 int32"), "unexpected `int32`")
    assertEq(errorOf<DeriveInput>("struct match"), "expected a name, found keyword `match`")
    var e = Error.new(Span.callSite(), "first")
    e.combine(Error.new(Span.callSite(), "second"))
    assertEq(e.messages(), vec["first", "second"])
}

@test
func expressions() {
    match parseStr<Expr>("a.b.c").unwrap() {
        Expr.Path(p) => assertEq(p.path.toText(), "a.b.c")
        _ => panic("not a path")
    }
    match parseStr<Expr>("1 + 2").unwrap() {
        Expr.Verbatim(t) => assertEq(flat(t), tokens("1 + 2"))
        _ => panic("not verbatim")
    }
    let m: Meta = parseStr("bound = \"T: Clone\"").unwrap()
    let nv = m.requireNameValue().unwrap()
    match &nv.value {
        Expr.Lit(l) => match &l.lit {
            Lit.Str(s) => assertEq(s.value(), "T: Clone")
            _ => panic("not a string")
        }
        _ => panic("not a literal")
    }
}
