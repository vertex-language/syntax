# syntax

A parser for Vertex source tokens, for procedural macros, after Rust's
[syn](https://github.com/dtolnay/syn).

```vertex
import { TokenStream } from "macros"
import { DeriveInput, parse } from "syntax"

@deriveMacro(MyTrait, attributes(myTrait))
public func deriveMyTrait(input: TokenStream) -> TokenStream {
    let input: DeriveInput = match parse(input) {
        Ok(v) => v
        Err(e) => return e.toCompileError()
    }
    // ...
}
```

- `Parse`, `ParseBuffer`, `parse`, `parseStr`, and `Error` (`toCompileError`
  emits compiler diagnostics at the failing token spans).
- `DeriveInput`, `Data`, `Fields`, `Field`, `Variant`, `Attribute`, `Meta`,
  `Visibility`, `Generics` (`splitForImpl`, `makeWhereClause`), `WhereClause`,
  `Path`, `Type`, `Lit`, `Expr`, and `ToTokens` for all of them.
- Features:
  - `derive` (default): `DeriveInput`, types, generics, attributes, and
    expressions.
  - `full`: functions (`ItemFn`), `implement` blocks (`ItemImpl`), traits
    (`ItemTrait`), files, statements, and the rest of the item grammar.

## License

[MIT](LICENSE). It's ported from syn, by David Tolnay and its contributors,
which is offered under MIT or Apache 2.0 and used here under MIT.
