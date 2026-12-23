Each version is tagged `is_refusal_vocabulary-vX.Y.Z` on the commit it is
published from.

## 0.2.0

- `Refusal` is a sealed class of three cases, so a reader switches on them
  rather than checking fields for null: `RefusalOfPart` (`part`),
  `RefusalSayingSentence` (`sentence`) and `RefusalWrappingCause`
  (`cause`, `context`). `Refusal.of`, `.because` and `.within` still make
  them.
- `replacingForeignRefusal` takes the `Refusal` to throw instead of a
  part, so the replacement can be any case.
- `parsedOrRefused` also replaces a `FormatException` its `parse` throws.
- A decoder of JSON refuses with checked_json's `JsonFieldException`, which
  names the whole path a read took, rather than with `Refusal`.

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
