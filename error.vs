package syntax

import { Diagnostic, Span, ToTokens, TokenStream } from "macros"
import { Display, Debug, Formatter, Result as FmtResult } from "fmt"
import { Result as CoreResult } from "result"

/// A parse result.
public type Result<T> = CoreResult<T, Error>

/// What's wrong with a macro's input: one or more messages, each at a span
/// (`syn::Error`).
@derive(Clone)
public struct Error {
    messages: Vec<(Span, String)>
}

implement Error {
    /// An error at `span`.
    public func new(span: Span, message: &string) -> Error {
        Error { messages: vec[(span, message.toString())] }
    }

    /// An error at the first token of `tokens`.
    public func newSpanned<T: ToTokens>(tokens: &T, message: &string) -> Error {
        Error.new(spanOf(tokens), message)
    }

    /// The first message's span.
    public func span(&self) -> Span { self.messages[0].0 }

    /// Adds `other`'s messages after these.
    public func combine(&mut self, other: Error) {
        for m in other.messages {
            self.messages.push(m)
        }
    }

    /// The messages, in order.
    public func messages(&self) -> Vec<String> {
        self.messages.iter().map(func(m) { m.1.clone() }).collect()
    }

    /// Reports each message as a compile error at its span, and gives the
    /// tokens for the macro to return in place of its output, which are
    /// none (`syn::Error::to_compile_error`).
    public func toCompileError(&self) -> TokenStream {
        for (span, message) in self.messages.iter() {
            Diagnostic.error(*span, message.asStr()).emit()
        }
        TokenStream.new()
    }

    /// As `toCompileError`, taking the error.
    public func intoCompileError(self) -> TokenStream { self.toCompileError() }
}

implement Display for Error {
    func fmt(&self, f: &mut Formatter) -> FmtResult {
        f.writeStr(self.messages[0].1.asStr())
    }
}

implement Debug for Error {
    func fmt(&self, f: &mut Formatter) -> FmtResult {
        f.writeStr("Error(")?
        var first = true
        for (_, m) in self.messages.iter() {
            if !first {
                f.writeStr(", ")?
            }
            first = false
            Debug.fmt(m, f)?
        }
        f.writeStr(")")
    }
}

/// The span of `tokens`' first token, or the call site when there's none
/// (`syn::spanned::Spanned`).
public func spanOf<T: ToTokens + ?Sized>(tokens: &T) -> Span {
    let s = tokens.toTokenStream()
    match s.trees().first() {
        Some(t) => t.span()
        None => Span.callSite()
    }
}
