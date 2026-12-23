/// The one refusal a decoder throws, [Refusal], and the words it is made
/// of: the [RefusablePart]s of input it can name and the
/// [RefusableSentence]s it can say.
///
/// Only an enum can implement either, so a refusal's words are fixed when
/// the package that refuses is compiled, and none of the text being
/// refused can become part of them. A refusal's message may be passed on to
/// a post, a log or the logbook.
library;

import 'package:checked_json/checked_json.dart' show JsonObject;

/// A part of input a decoder can refuse, as the field it is in and what
/// that field should have been.
///
/// Only an enum can implement this, since it implements [Enum], and an
/// enum's values are constants. Each package that decodes keeps its own
/// enum of the parts it reads.
abstract interface class RefusablePart implements Enum {
  /// The field refused, as the wire names it.
  String get field;

  /// What [field] should have been, as a phrase: `an entry hash`.
  String get wanted;
}

/// A sentence a refusal can say that is tied to no one field, or the
/// context it wraps another refusal in.
///
/// Only an enum can implement this, for the same reason as [RefusablePart].
/// Each package that refuses keeps its own enum of the sentences it says.
abstract interface class RefusableSentence implements Enum {
  /// The sentence: `a rules version read as a decision`.
  String get sentence;
}

/// A refusal of input, whose [message] holds none of that input's text.
///
/// Its words are a [RefusablePart] or a [RefusableSentence], and it can
/// wrap another [Refusal] in a sentence of context. It extends
/// [FormatException] so a catch of `on FormatException` catches it, and it
/// is `final` so no subtype can carry other words.
final class Refusal extends FormatException {
  /// A refusal of [part]: `` `field` is not wanted ``.
  const Refusal.of(RefusablePart this.part) : sentence = null, cause = null;

  /// A refusal tied to no one field, saying [sentence].
  const Refusal.because(RefusableSentence this.sentence)
    : part = null,
      cause = null;

  /// [cause], with [sentence] as its context: `sentence: cause`.
  const Refusal.within(Refusal this.cause, RefusableSentence this.sentence)
    : part = null;

  /// The part refused, when this refuses one directly.
  final RefusablePart? part;

  /// What this says when it refuses no part directly: the whole reason, or
  /// the context of [cause].
  final RefusableSentence? sentence;

  /// The refusal this one wraps, when it wraps one.
  final Refusal? cause;

  @override
  String get message => switch ((part, sentence, cause)) {
    (final RefusablePart part, _, _) => '`${part.field}` is not ${part.wanted}',
    (null, final RefusableSentence context, final Refusal cause) =>
      '${context.sentence}: ${cause.message}',
    (null, final RefusableSentence sentence, null) => sentence.sentence,
    // Each constructor sets a part or a sentence, so this is never reached.
    (null, null, _) => throw StateError('a refusal with no words'),
  };

  @override
  String toString() => 'Refusal: $message';
}

/// What [decode] returns, where [decode] is another package's decoder for
/// [part]. Its refusal may repeat what it was given unless it is a
/// [Refusal], so any other [FormatException] is replaced with a refusal of
/// [part]; a [Refusal] passes through.
T replacingForeignRefusal<T>(RefusablePart part, T Function() decode) {
  try {
    return decode();
  } on Refusal {
    rethrow;
  } on FormatException {
    throw Refusal.of(part);
  }
}

/// [json]'s field for [part], read by [parse] when it is a string; a refusal
/// of [part] when it is absent, isn't a string, or [parse] returns null or
/// throws a [FormatException] that isn't a [Refusal]. [part]'s field is looked up as a key of [json] itself, so it must be one
/// of [json]'s own keys, never a dotted label such as `settings.effort`.
T parsedOrRefused<T extends Object>(
  JsonObject json,
  RefusablePart part,
  T? Function(String) parse,
) =>
    switch (json.raw(part.field)) {
      final String text => replacingForeignRefusal(part, () => parse(text)),
      _ => null,
    } ??
    (throw Refusal.of(part));
