/// The one refusal a decoder throws, [Refusal], and the words it is made
/// of: the [RefusablePart]s of input it can name and the
/// [RefusableSentence]s it can say.
///
/// Only an enum can implement either, so a refusal's words are fixed when
/// the package that refuses is compiled, and none of the text being refused
/// can become part of them. A refusal's message may be passed on to a post,
/// a log or the logbook.
///
/// A decoder of JSON refuses with checked_json's `JsonFieldException`
/// instead, which names the whole path a read took.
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
/// It is one of three cases: a [RefusalOfPart], a [RefusalSayingSentence],
/// or a [RefusalWrappingCause] that puts another refusal in a sentence of
/// context. It extends [FormatException] so a catch of `on FormatException`
/// catches it, and it is `sealed` so no type outside this library can carry
/// other words.
sealed class Refusal extends FormatException {
  const Refusal._();

  /// A refusal of [part]: `` `field` is not wanted ``.
  const factory Refusal.of(RefusablePart part) = RefusalOfPart._;

  /// A refusal tied to no one field, saying [sentence].
  const factory Refusal.because(RefusableSentence sentence) =
      RefusalSayingSentence._;

  /// [cause], with [context] before it: `context: cause`.
  const factory Refusal.within(Refusal cause, RefusableSentence context) =
      RefusalWrappingCause._;

  @override
  String get message => switch (this) {
    RefusalOfPart(:final part) => '`${part.field}` is not ${part.wanted}',
    RefusalSayingSentence(:final sentence) => sentence.sentence,
    RefusalWrappingCause(:final cause, :final context) =>
      '${context.sentence}: ${cause.message}',
  };

  @override
  String toString() => 'Refusal: $message';
}

/// A refusal of one [part] of input. Made by [Refusal.of].
final class RefusalOfPart extends Refusal {
  const RefusalOfPart._(this.part) : super._();

  /// The part refused.
  final RefusablePart part;
}

/// A refusal tied to no one field, saying [sentence]. Made by
/// [Refusal.because].
final class RefusalSayingSentence extends Refusal {
  const RefusalSayingSentence._(this.sentence) : super._();

  /// The whole reason.
  final RefusableSentence sentence;
}

/// Another refusal, [cause], put in a sentence of [context]. Made by
/// [Refusal.within].
final class RefusalWrappingCause extends Refusal {
  const RefusalWrappingCause._(this.cause, this.context) : super._();

  /// The refusal wrapped.
  final Refusal cause;

  /// What is said before [cause].
  final RefusableSentence context;
}

/// What [decode] returns, where [decode] is a decoder from another package.
/// A [Refusal] passes through. Any other [FormatException], checked_json's
/// `JsonFieldException` included, is replaced with [replacement]: what
/// another package throws is only as safe as that package's own checks,
/// and a path it began from a fresh read (`without`, `withFields`) starts
/// at that read, not where [decode] was reading.
T replacingForeignRefusal<T>(Refusal replacement, T Function() decode) {
  try {
    return decode();
  } on Refusal {
    rethrow;
  } on FormatException {
    throw replacement;
  }
}

/// [json]'s field for [part], read by [parse] when it is a string; a refusal
/// of [part] when it is absent, isn't a string, or [parse] returns null or
/// throws a [FormatException] that isn't a [Refusal]. [part]'s field is
/// looked up as a key of [json] itself, so it must be one of [json]'s own
/// keys, never a dotted label such as `settings.effort`.
T parsedOrRefused<T extends Object>(
  JsonObject json,
  RefusablePart part,
  T? Function(String) parse,
) {
  final refusal = Refusal.of(part);
  return switch (json.raw(part.field)) {
        final String text => replacingForeignRefusal(
          refusal,
          () => parse(text),
        ),
        _ => null,
      } ??
      (throw refusal);
}
