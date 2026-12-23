/// The one refusal a decoder throws, [Refusal], and the words it is made
/// of: the [RefusableValue]s and [RefusablePart]s of input it can name and
/// the [RefusableSentence]s it can say.
///
/// Only an enum can implement any of these, so those words are fixed when
/// the package that refuses is compiled, and none of the text being refused
/// can become part of them. A [RefusalAtPath] is the exception: its path,
/// and its phrase when [keepingCheckedJsonPaths] copied it from a
/// `JsonFieldException`, are checked_json's, and hold no sender text only
/// as far as checked_json's own guards hold (see [RefusalAtPath.path]).
/// A refusal's message may be passed on to a post, a log or the logbook.
library;

import 'package:checked_json/checked_json.dart'
    show
        FieldPath,
        JsonBoolean,
        JsonFieldException,
        JsonList,
        JsonNull,
        JsonNumber,
        JsonObject,
        JsonString,
        JsonValue;

/// What a refused value should have been, for a decoder that reads a value
/// wherever its caller found it.
///
/// Only an enum can implement this, since it implements [Enum], and an
/// enum's values are constants. Each package that decodes keeps its own
/// enum of what it reads.
abstract interface class RefusableValue implements Enum {
  /// What the value should have been, as a phrase: `an entry hash`.
  String get wanted;
}

/// A part of input a decoder can refuse, as the field it is in and what
/// that field should have been.
///
/// Only an enum can implement this, for the same reason as
/// [RefusableValue].
abstract interface class RefusablePart implements RefusableValue {
  /// The field refused, as the wire names it.
  String get field;
}

/// A sentence a refusal can say that is tied to no one field, or the
/// context it wraps another refusal in.
///
/// Only an enum can implement this, for the same reason as
/// [RefusableValue]. Each package that refuses keeps its own enum of the
/// sentences it says.
abstract interface class RefusableSentence implements Enum {
  /// The sentence: `a rules version read as a decision`.
  String get sentence;
}

/// A refusal of input, whose [message] holds none of that input's text.
///
/// It is one of four cases: a [RefusalOfPart], a [RefusalAtPath], a
/// [RefusalSayingSentence], or a [RefusalWrappingCause] that puts another
/// refusal in a sentence of context. Every case's words are enum constants
/// but a [RefusalAtPath]'s, which rest on checked_json. It extends [FormatException] so a
/// catch of `on FormatException` catches it, and it is `sealed` so no type
/// outside this library can carry other words.
sealed class Refusal extends FormatException {
  const Refusal._();

  /// A refusal of [part]: `` `field` is not wanted ``.
  const factory Refusal.of(RefusablePart part) = RefusalOfPart._;

  /// A refusal of the value at [path], which should have been [value]:
  /// `` `quotes[2].author` is not an actor ``. Build [path] from the value
  /// being read (`json.path`), so it names the whole way the read took.
  factory Refusal.at(FieldPath path, RefusableValue value) =>
      RefusalAtPath._(path, value.wanted);

  /// A refusal tied to no one field, saying [sentence].
  const factory Refusal.because(RefusableSentence sentence) =
      RefusalSayingSentence._;

  /// [cause], with [context] before it: `context: cause`.
  const factory Refusal.within(Refusal cause, RefusableSentence context) =
      RefusalWrappingCause._;

  @override
  String get message => switch (this) {
    RefusalOfPart(:final part) => '`${part.field}` is not ${part.wanted}',
    RefusalAtPath(:final path, :final wanted) =>
      path.isEmpty ? 'the value is not $wanted' : '`$path` is not $wanted',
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

/// A refusal of the value at [path]. Made by [Refusal.at], and by
/// [keepingCheckedJsonPaths] from checked_json's [JsonFieldException].
final class RefusalAtPath extends Refusal {
  const RefusalAtPath._(this.path, this.wanted) : super._();

  /// Where the value is, from where the read began. For a value read through
  /// `decode` or `parse`, checked_json names a sender's key only by its
  /// position; checked_json's
  /// `test/refusals_repeat_nothing_sent_test.dart` is the contract that its
  /// paths and phrases repeat nothing sent. A sender's map copied in with `JsonObject.of`, `withFields`
  /// or `MutableJsonObject` would have its keys named in the path, so wire
  /// JSON never goes in that way.
  final FieldPath path;

  /// What the value should have been, as a phrase: a [RefusableValue]'s,
  /// or one checked_json's `WantedPhrase` holds.
  final String wanted;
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
/// [JsonFieldException] included, is replaced with [replacement]: what
/// another package throws is only as safe as that package's own checks,
/// and a path it began from a fresh read (`without`, `withFields`, a JSON
/// string decoded inside a value) starts at that read, not where [decode]
/// was reading.
T replacingForeignRefusal<T>(Refusal replacement, T Function() decode) {
  try {
    return decode();
  } on Refusal {
    rethrow;
  } on FormatException {
    throw replacement;
  }
}

/// What [read] returns, where [read] is this package's own checked_json
/// reads of a value it holds. A [Refusal] passes through; a
/// [JsonFieldException] becomes a [RefusalAtPath] at the same path; any
/// other [FormatException] is replaced with [replacement].
///
/// Only around reads whose paths continue the value's own: never around
/// another package's decoder, nor a read that starts afresh (`without`,
/// `withFields`, `JsonObject.of`, a JSON string decoded inside a value).
/// Those go in [replacingForeignRefusal].
T keepingCheckedJsonPaths<T>(Refusal replacement, T Function() read) {
  try {
    return read();
  } on Refusal {
    rethrow;
    // refusal-ok: keeps a checked_json refusal's path and phrase only.
  } on JsonFieldException catch (e) {
    throw RefusalAtPath._(e.path, e.wanted);
  } on FormatException {
    throw replacement;
  }
}

/// [json]'s field for [part], read by [parse] when it is a string; a refusal
/// of [part] when it is absent, isn't a string, or [parse] returns null or
/// throws a [FormatException] that isn't a [Refusal]. [part]'s field is
/// looked up as a key of [json] itself, so it must be one of [json]'s own keys, never a dotted label
/// such as `settings.effort`.
T parsedOrRefused<T extends Object>(
  JsonObject json,
  RefusablePart part,
  T? Function(String) parse,
) {
  final refusal = Refusal.of(part);
  return switch (json.raw(part.field)) {
        final String text => _parsedOrRefused(refusal, parse, text),
        _ => null,
      } ??
      (throw refusal);
}

/// [value] read by [parse] when it is a string; a refusal at [value]'s path
/// saying it should have been [wanted] when it isn't a string, or [parse]
/// returns null or throws a [FormatException] that isn't a [Refusal].
T valueParsedOrRefused<T extends Object>(
  JsonValue value,
  RefusableValue wanted,
  T? Function(String) parse,
) {
  final refusal = Refusal.at(value.path, wanted);
  return switch (value) {
        JsonString(value: final text) => _parsedOrRefused(refusal, parse, text),
        JsonObject() ||
        JsonList() ||
        JsonNumber() ||
        JsonBoolean() ||
        JsonNull() => null,
      } ??
      (throw refusal);
}

/// [text] read by [parse], with any [FormatException] it throws but a
/// [Refusal] replaced by [refusal]. A [JsonFieldException] is replaced too:
/// [parse] decoding [text] as JSON itself would start its path where that
/// inner read began, not where [text] is.
T? _parsedOrRefused<T>(
  Refusal refusal,
  T? Function(String) parse,
  String text,
) {
  try {
    return parse(text);
  } on Refusal {
    rethrow;
  } on FormatException {
    throw refusal;
  }
}
