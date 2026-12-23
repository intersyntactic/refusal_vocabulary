import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart';
import 'package:test/test.dart';

enum _Part implements RefusablePart {
  hash('hash', 'an entry hash'),
  effort('settings.effort', 'an effort level');

  const _Part(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

enum _Sentence implements RefusableSentence {
  noHeader('no `<kind>\\n<previous>\\n` header'),
  notAChoice('not a settings choice');

  const _Sentence(this.sentence);

  @override
  final String sentence;
}

const _sent = 'SENT-TEXT-7f3a';

/// The message of the [FormatException] [f] throws, or null when it throws
/// none.
String? _refusal(void Function() f) {
  try {
    f();
    return null;
  } on Refusal catch (refusal) {
    return refusal.message;
  }
}

void main() {
  group('a refusal says', () {
    test('what a part should have been', () {
      expect(
        const Refusal.of(_Part.hash).message,
        '`hash` is not an entry hash',
      );
    });

    test('its sentence', () {
      expect(
        const Refusal.because(_Sentence.noHeader).message,
        r'no `<kind>\n<previous>\n` header',
      );
    });

    test('its context, then the refusal it wraps', () {
      expect(
        const Refusal.within(
          Refusal.within(Refusal.of(_Part.effort), _Sentence.notAChoice),
          _Sentence.noHeader,
        ).message,
        r'no `<kind>\n<previous>\n` header: not a settings choice: '
        '`settings.effort` is not an effort level',
      );
    });

    test('its message in toString, and nothing else', () {
      expect(
        const Refusal.of(_Part.hash).toString(),
        'Refusal: `hash` is not an entry hash',
      );
    });
  });

  test('each case keeps its words, to switch on', () {
    String said(Refusal refusal) => switch (refusal) {
      RefusalOfPart(:final part) => 'part ${part.name}',
      RefusalSayingSentence(:final sentence) => 'sentence ${sentence.name}',
      RefusalWrappingCause(:final cause, :final context) =>
        '${context.name} around ${said(cause)}',
    };
    expect(
      [
        said(const Refusal.of(_Part.hash)),
        said(const Refusal.because(_Sentence.noHeader)),
        said(
          const Refusal.within(Refusal.of(_Part.effort), _Sentence.notAChoice),
        ),
      ],
      ['part hash', 'sentence noHeader', 'notAChoice around part effort'],
    );
  });

  test('a refusal is a FormatException with no source or offset', () {
    Object thrown = 0;
    try {
      throw const Refusal.of(_Part.hash);
    } on FormatException catch (e) {
      thrown = e;
      expect(e.source, isNull);
      expect(e.offset, isNull);
    }
    expect(thrown, isA<Refusal>());
  });

  group('replacingForeignRefusal', () {
    test('returns what the decoder returns', () {
      expect(replacingForeignRefusal(const Refusal.of(_Part.hash), () => 7), 7);
    });

    test('replaces a foreign refusal, dropping its text', () {
      expect(
        _refusal(
          () => replacingForeignRefusal<int>(
            const Refusal.of(_Part.hash),
            () => throw const FormatException(_sent, _sent, 0),
          ),
        ),
        '`hash` is not an entry hash',
      );
    });

    test('replaces a checked_json refusal too', () {
      final json = JsonObject.of({
        'quotes': [
          {'text': 1},
        ],
      });
      expect(
        _refusal(
          () => replacingForeignRefusal(
            const Refusal.of(_Part.hash),
            () => json.value('quotes').asList()[0].asObject().string('text'),
          ),
        ),
        '`hash` is not an entry hash',
      );
    });

    test('passes a Refusal through unchanged', () {
      expect(
        _refusal(
          () => replacingForeignRefusal<int>(
            const Refusal.of(_Part.hash),
            () => throw const Refusal.because(_Sentence.noHeader),
          ),
        ),
        r'no `<kind>\n<previous>\n` header',
      );
    });
  });

  group('parsedOrRefused', () {
    int? parse(String text) => text == 'good' ? 1 : null;
    int foreign(String text) => throw FormatException(text);

    test('reads a field parse accepts', () {
      expect(
        parsedOrRefused(JsonObject.of({'hash': 'good'}), _Part.hash, parse),
        1,
      );
    });

    test('refuses a field that is absent, not a string, or refused, '
        'repeating none of it', () {
      final refusals = [
        _refusal(() => parsedOrRefused(JsonObject.of({}), _Part.hash, parse)),
        _refusal(
          () => parsedOrRefused(
            JsonObject.of({
              'hash': [_sent],
            }),
            _Part.hash,
            parse,
          ),
        ),
        _refusal(
          () => parsedOrRefused(
            JsonObject.of({'hash': _sent}),
            _Part.hash,
            parse,
          ),
        ),
        _refusal(
          () => parsedOrRefused(
            JsonObject.of({'hash': _sent}),
            _Part.hash,
            foreign,
          ),
        ),
      ];
      expect(refusals, everyElement('`hash` is not an entry hash'));
    });
  });
}
