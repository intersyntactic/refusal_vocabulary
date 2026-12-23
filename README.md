# is_refusal_vocabulary

The one refusal every intersyntactic decoder throws when it rejects input,
and the guarantee it carries: its message holds no text that came from
outside, so it can't carry text a sender wrote into a post, a log or the logbook.

## How the guarantee holds

A `Refusal`'s words come only from enums. A package that decodes declares
the parts of input it reads and the sentences it says:

```dart
enum ChoicePart implements RefusablePart {
  event('event', 'an entry hash');

  const ChoicePart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

enum ChoiceSentence implements RefusableSentence {
  notAChoice('not a settings choice');

  const ChoiceSentence(this.sentence);

  @override
  final String sentence;
}
```

`RefusablePart` and `RefusableSentence` both implement `Enum`, so only an
enum can implement them, and an enum's values are constants. A string made
at run time has nowhere to go: no constructor of `Refusal` takes one.

```dart
throw const Refusal.of(ChoicePart.event);
// `event` is not an entry hash

throw const Refusal.because(ChoiceSentence.notAChoice);
// not a settings choice

} on Refusal catch (refusal) {
  throw Refusal.within(refusal, ChoiceSentence.notAChoice);
  // not a settings choice: `event` is not an entry hash
}
```

`Refusal` extends `FormatException`, so an `on FormatException` catch
still catches it.

## What it doesn't cover

The type governs how a refusal is built. Where text flows is held
elsewhere:

- A `FormatException` another package throws can still repeat what it was
  given. Wrap a foreign decoder in `replacingForeignRefusal`, which
  replaces any refusal that isn't a `Refusal` with one of your own.
- is_lint_rules reports building a `FormatException` or
  `JsonFieldException` in `lib/`, and a catch that binds anything but a
  `Refusal`.
- A package's own tests should plant a marker in each field a sender
  writes and check that no refusal repeats it, since only that catches
  what dependencies throw.
