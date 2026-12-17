name = "syntax"
version = "0.1.0"
vertex = "0.2"

defaultFeatures { "derive" }

features {
    // What `derive` macros need: `DeriveInput`, types, generics, attributes.
    derive {}
    // Functions, `implement` blocks and the rest of the items.
    full {}
}
