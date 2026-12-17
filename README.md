# syntax

Vertex syntax tree and parser for [Vertex](https://github.com/vertex-language/vertex) procedural macros, parsing `macros.TokenStream` inputs into structured AST nodes that implement `macros.ToTokens`.

## Installation

Install [Vertex](https://github.com/vertex-language/vertex) if you haven't yet:

```bash
# Linux and macOS
curl -fsSL https://vertex-language.github.io/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://vertex-language.github.io/install.ps1 | iex
```

Then add `syntax` to your macro module:

```bash
vertex add syntax
```

## Usage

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

Or add `syntax` manually in `vs.mod`:

```pkl
deps {
    syntax = "*"
}
```

### Features

- `derive` *(default)* — `DeriveInput`, `Data`, `Fields`, `Field`, `Variant`, `Type`, `Path`, `Generics`, `Attribute`, `Meta`, `Lit`, `ParseBuffer`, and `Error`.
- `full` — adds full item, statement, and expression parsing (`Item`, `ItemFunc`, `ItemImpl`, `Block`, `Expr`, `Stmt`, `File`).

Enable `full` with `vertex add syntax -F full`, or in `vs.mod`:

```pkl
deps {
    syntax { features { "full" } }
}
```

### Inspecting Struct Fields

Walk `input.data` and `Attribute` metadata to inspect field names, types, and `@attr(...)` arguments:

```vertex
import { Data, DeriveInput, Fields, parseStr } from "syntax"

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

### Parsing Full Items (`full` feature)

With `full` enabled, parse functions, `implement` blocks, or complete source files:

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

## Testing

```bash
vertex test
```

## License

MIT — see [LICENSE](LICENSE).
