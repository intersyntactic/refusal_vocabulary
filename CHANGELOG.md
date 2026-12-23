Each version is tagged `is_refusal_vocabulary-vX.Y.Z` on the commit it is
published from.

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
