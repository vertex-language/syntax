package syntax

import { Delimiter, Group, Ident, Punct, Spacing, Span, ToTokens, TokenStream, TokenTree } from "macros"

/// Appends the punctuation `p` (`->`, `.`, `:`), its marks joined.
public func pushPunct(tokens: &mut TokenStream, p: &string, span: Span) {
    let chars: Vec<char> = p.chars().collect()
    var k: uint = 0
    while k < chars.len() {
        let spacing = if k + 1 < chars.len() { Spacing.Joint } else { Spacing.Alone }
        tokens.push(TokenTree.Punct(Punct.withSpan(chars[k], spacing, span, false)))
        k += 1
    }
}

/// Appends the name or keyword `word`.
public func pushWord(tokens: &mut TokenStream, word: &string, span: Span) {
    tokens.push(TokenTree.Ident(Ident.new(word, span)))
}

/// Appends a group holding `inner`.
public func pushGroup(tokens: &mut TokenStream, delimiter: Delimiter, inner: TokenStream, span: Span) {
    tokens.push(TokenTree.Group(Group.withSpans(delimiter, inner, span, span, span, false, false)))
}

/// Appends each item, with `, ` between them.
public func pushCommaList<T: ToTokens>(tokens: &mut TokenStream, items: &[T], span: Span) {
    var first = true
    for item in items {
        if !first {
            pushPunct(tokens, ",", span)
        }
        first = false
        item.toTokens(tokens)
    }
}

/// `tokens` with its first token starting a line.
public func onNewLine(tokens: TokenStream) -> TokenStream {
    var tokens = tokens
    tokens.setStartsLine(true)
    tokens
}
