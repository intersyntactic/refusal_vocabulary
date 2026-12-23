Each version is tagged `is_refusal_vocabulary-vX.Y.Z` on the commit it is
published from.

## 0.2.0

- `Refusal` is a sealed class of four cases, so a reader switches on them
  rather than checking fields for null: `RefusalOfPart` (`part`),
  `RefusalAtPath` (`path`, `wanted`), `RefusalSayingSentence` (`sentence`)
  and `RefusalWrappingCause` (`cause`, `context`). `Refusal.of`,
  `.because` and `.within` still make them.
- `Refusal.at(path, value)` refuses the value at a checked_json
  `FieldPath`: `` `quotes[2].author` is not an actor ``. Its words are a
  `RefusableValue`, a new enum-only interface holding `wanted`, which
  `RefusablePart` now extends.
- `replacingForeignRefusal` takes the `Refusal` to throw instead of a
  part. It still replaces a `JsonFieldException`, since another package's
  path may start from a fresh read or rest on that package's checks.
- `keepingCheckedJsonPaths(replacement, read)`, around a package's own
  checked_json reads, turns a `JsonFieldException` into a `RefusalAtPath`
  at the same path.
- `valueParsedOrRefused(value, wanted, parse)`, for a decoder that reads a
  value wherever its caller found it, refuses at that value's path.

## 0.1.0

- `Refusal`, the one refusal a decoder throws. It extends `FormatException`,
  is `final`, and is made three ways: `Refusal.of(part)` says
  `` `field` is not <wanted> ``, `Refusal.because(sentence)` says a
  sentence tied to no field, and `Refusal.within(cause, sentence)` says
  `<sentence>: <cause>` and keeps `cause` to switch on.
- `RefusablePart` and `RefusableSentence`, which only an enum can
  implement, so every word of a refusal is a constant of the package that
  refuses.
- `replacingForeignRefusal` and `parsedOrRefused`, moved from
  is_relayed_event_vocabulary.
