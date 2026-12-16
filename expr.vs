package syntax

import { Delimiter, ToTokens, TokenStream, TokenTree } from "macros"

/// An expression (`syn::Expr`). A literal or a path is parsed; anything
/// else is kept as its tokens, which is all a derive needs of one: an
/// enum's discriminant, or a value in an attribute.
@derive(Clone)
public enum Expr {
    /// `"text"`, `42`, `true`
    Lit(ExprLit)
    /// `a.b.c`
    Path(ExprPath)
    /// Any other expression, as written.
    Verbatim(TokenStream)
}

@derive(Clone)
public struct ExprLit {
    public lit: Lit
}

@derive(Clone)
public struct ExprPath {
    public path: Path
}

implement Parse for Expr {
    /// The tokens up to a `,` or `;`, a line break that ends the
    /// expression, or the end.
    func parse(input: &mut ParseBuffer) -> Result<Expr> {
        var tokens = TokenStream.new()
        while let Some(t) = input.peekTree() {
            if !tokens.isEmpty() && input.atStatementEnd() {
                break
            }
            if let TokenTree.Punct(p) = t {
                if p.asChar() == ',' || p.asChar() == ';' {
                    break
                }
            }
            tokens.push(input.next().unwrap())
        }
        if tokens.isEmpty() {
            return Err(input.expected("an expression"))
        }
        var whole = ParseBuffer.new(tokens.clone())
        if whole.peekLiteral() || whole.peekWord("true") || whole.peekWord("false") {
            if let Ok(lit) = whole.parse<Lit>() {
                if whole.isEmpty() {
                    return Ok(Expr.Lit(ExprLit { lit }))
                }
            }
        }
        var whole = ParseBuffer.new(tokens.clone())
        if let Ok(path) = whole.parse<Path>() {
            if whole.isEmpty() {
                return Ok(Expr.Path(ExprPath { path }))
            }
        }
        Ok(Expr.Verbatim(tokens))
    }
}

implement ToTokens for Expr {
    func toTokens(&self, tokens: &mut TokenStream) {
        match self {
            Expr.Lit(l) => l.lit.toTokens(tokens)
            Expr.Path(p) => p.path.toTokens(tokens)
            Expr.Verbatim(v) => v.toTokens(tokens)
        }
    }
}
