# syntax

A Vertex syntax tree and parser for procedural macros. Parses `macros.TokenStream` inputs into structured AST nodes (`DeriveInput`, `Data`, `Fields`, `Variant`, `Type`, `Path`, `Generics`, `Attribute`, `Meta`, `Lit`, and full items) that also implement `macros.ToTokens` for seamless use with `quote`.

## Installation

Add `syntax` to your macro module's `vs.mod`:

```text
require syntax git https://github.com/vertex-language/syntax
```

Or with the CLI:

```bash
vertex add syntax --git https://github.com/vertex-language/syntax
```

### Features

- `derive` *(default)* — `DeriveInput`, `Data`, `Fields`, `Field`, `Variant`, `Type`, `Path`, `Generics`, `Attribute`, `Meta`, `Lit`, `ParseBuffer`, and `Error`.
- `full` — adds full item, statement, and expression parsing (`Item`, `ItemFunc`, `ItemImpl`, `Block`, `Expr`, `Stmt`, `File`).

Enable `full` in `vs.mod`:

```text
require syntax git https://github.com/vertex-language/syntax features full
```

## Examples

### Parsing a `@deriveMacro` Input

Use `parseMacroInput` to parse the incoming `TokenStream` into a `DeriveInput`, split generics for an `implement` block, and report syntax errors with `e.toCompileError()`:

```vertex
import { TokenStream } from "macros"
import { quote } from "quote"
import { DeriveInput, parseMacroInput } from "syntax"

@deriveMacro(TypeName)
public func deriveTypeName(input: TokenStream) -> TokenStream {
    let input: DeriveInput = match parseMacroInput(input) {
        Ok(i) => i
        Err(e) => return e.toCompileError()
    }
    let name = &input.ident
    let (implGenerics, tyGenerics, whereClause) = input.generics.splitForImpl()
    quote {
        implement #implGenerics #name #tyGenerics #whereClause {
            public func typeName() -> &static string {
                stringify(#name)
            }
        }
    }
}
```

### Inspecting Struct Fields and Attributes

Walk `input.data` and `Attribute` metadata to read field names, types, and `@attr(...)` arguments:

```vertex
import { Data, DeriveInput, Fields, Meta, parseStr } from "syntax"

func describeStruct(src: &string) -> syntax.Result<Vec<string>> {
    let input: DeriveInput = parseStr(src)?
    var out: Vec<string> = Vec.new()
    match &input.data {
        Data.Struct(s) => match &s.fields {
            Fields.Named(named) => {
                for field in named.named.iter() {
                    if let Some(ident) = &field.ident {
                        out.push(ident.name().toString())
                    }
                }
            }
            _ => {}
        }
        _ => {}
    }
    Ok(out)
}
```

### Parsing Full Items (`feature full`)

With the `full` feature enabled, parse functions, `implement` blocks, or whole source files:

```vertex
import { File, Item, parseStr } from "syntax"

func listFunctions(source: &string) -> syntax.Result<Vec<string>> {
    let file: File = parseStr(source)?
    var names: Vec<string> = Vec.new()
    for item in file.items.iter() {
        match item {
            Item.Func(f) => names.push(f.sig.ident.name().toString())
            _ => {}
        }
    }
    Ok(names)
}
```

## License

MIT — see [LICENSE](LICENSE).
