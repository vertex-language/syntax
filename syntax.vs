/// Vertex source parsed into a syntax tree, for procedural macros (Rust's
/// `syn`).
///
/// ```vertex
/// import { TokenStream } from "macros"
/// import { quote } from "quote"
/// import { DeriveInput, parseMacroInput } from "syntax"
///
/// @deriveMacro(HelloName)
/// public func deriveHelloName(input: TokenStream) -> TokenStream {
///     let input: DeriveInput = match parseMacroInput(input) {
///         Ok(i) => i
///         Err(e) => return e.toCompileError()
///     }
///     let name = &input.ident
///     let (implGenerics, tyGenerics, whereClause) = input.generics.splitForImpl()
///     quote {
///         implement #implGenerics #name #tyGenerics #whereClause {
///             public func helloName() -> &static string { stringify(#name) }
///         }
///     }
/// }
/// ```
///
/// The tree has `syn`'s shapes and names, camelCased: `DeriveInput`, `Data`,
/// `Fields`, `Field`, `Variant`, `Type`, `Path`, `Generics`, `Attribute`,
/// `Meta`, `Lit`. Each prints back as tokens through `macros.ToTokens`, so
/// `quote` takes them as `#name`.
///
/// Vertex's grammar differs from Rust's in ways the tree keeps: lifetimes
/// have no `'` (a camelCase name in a lifetime's place is one), paths are
/// separated by `.`, fields and variants end at line breaks, and attributes
/// are `@name(…)`.
package syntax

import { Span, TokenStream } from "macros"

/// Parses `tokens` as a `T`, which must use all of them (`syn::parse2`).
public func parse<T: Parse>(tokens: TokenStream) -> Result<T> {
    var input = ParseBuffer.new(tokens)
    let value = T.parse(&mut input)?
    input.expectEnd()?
    Ok(value)
}

/// As `parse`, for a macro's input (`syn::parse_macro_input!`): on an error,
/// return `e.toCompileError()`.
public func parseMacroInput<T: Parse>(tokens: TokenStream) -> Result<T> {
    parse(tokens)
}

/// Lexes and parses `text` as a `T` (`syn::parse_str`).
public func parseStr<T: Parse>(text: &string) -> Result<T> {
    let tokens: TokenStream = match text.parse() {
        Ok(t) => t
        Err(e) => return Err(Error.new(Span.callSite(), format("{e}").asStr()))
    }
    parse(tokens)
}
