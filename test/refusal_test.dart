import 'package:checked_json/checked_json.dart' show JsonObject, JsonValue;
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

enum _Value implements RefusableValue {
  origin('an origin');

  const _Value(this.wanted);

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

    test('the whole path to a value, and what it should have been', () {
      final json = JsonObject.of({
        'under': {'origin': 1},
      });
      expect(
        Refusal.at(
          json.object('under').path.named('origin'),
          _Value.origin,
        ).message,
        '`under.origin` is not an origin',
      );
      expect(
        Refusal.at(JsonValue.parse('x').path, _Value.origin).message,
        'the value is not an origin',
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
      RefusalAtPath(:final path, :final wanted) => 'at $path: $wanted',
      RefusalSayingSentence(:final sentence) => 'sentence ${sentence.name}',
      RefusalWrappingCause(:final cause, :final context) =>
        '${context.name} around ${said(cause)}',
    };
    final json = JsonObject.of({
      'to': ['x'],
    });
    expect(
      [
        said(const Refusal.of(_Part.hash)),
        said(Refusal.at(json.value('to').asList()[0].path, _Value.origin)),
        said(const Refusal.because(_Sentence.noHeader)),
        said(
          const Refusal.within(Refusal.of(_Part.effort), _Sentence.notAChoice),
        ),
      ],
      [
        'part hash',
        'at to[0]: an origin',
        'sentence noHeader',
        'notAChoice around part effort',
      ],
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

  group('valueParsedOrRefused', () {
    String? parse(String text) => text == 'good' ? text : null;
    String foreign(String text) => throw FormatException(text);

    test('reads a value parse accepts', () {
      expect(
        valueParsedOrRefused(JsonValue.parse('good'), _Value.origin, parse),
        'good',
      );
    });

    test('refuses at the path the read took, repeating none of the value', () {
      final json = JsonObject.of({
        'sites': ['good', 'good', _sent, 2, _sent],
      });
      final sites = json.value('sites').asList();
      expect(
        [
          _refusal(() => valueParsedOrRefused(sites[2], _Value.origin, parse)),
          _refusal(() => valueParsedOrRefused(sites[3], _Value.origin, parse)),
          _refusal(
            () => valueParsedOrRefused(sites[4], _Value.origin, foreign),
          ),
        ],
        [
          '`sites[2]` is not an origin',
          '`sites[3]` is not an origin',
          '`sites[4]` is not an origin',
        ],
      );
    });
  });

  group('keepingCheckedJsonPaths', () {
    test('keeps the path of a checked_json refusal', () {
      final json = JsonObject.of({
        'quotes': [
          {'text': 1},
        ],
      });
      expect(
        _refusal(
          () => keepingCheckedJsonPaths(
            const Refusal.of(_Part.hash),
            () => json.value('quotes').asList()[0].asObject().string('text'),
          ),
        ),
        '`quotes[0].text` is not a string',
      );
    });

    test('replaces any other foreign refusal, dropping its text', () {
      expect(
        _refusal(
          () => keepingCheckedJsonPaths<int>(
            const Refusal.of(_Part.hash),
            () => throw const FormatException(_sent),
          ),
        ),
        '`hash` is not an entry hash',
      );
    });

    test('passes a Refusal through unchanged', () {
      expect(
        _refusal(
          () => keepingCheckedJsonPaths<int>(
            const Refusal.of(_Part.hash),
            () => throw const Refusal.because(_Sentence.noHeader),
          ),
        ),
        r'no `<kind>\n<previous>\n` header',
      );
    });
  });

  test('a path refusal from checked_json repeats nothing sent', () {
    final sent = JsonObject.decode(
      '{"$_sent": {"$_sent": ["$_sent", {"$_sent": 1}]}}',
    );
    JsonValue only(JsonValue v) =>
        v.asObject().decodedFields((value) => value).single.value;
    final inner = only(only(sent)).asList();
    final reads = <void Function()>[
      () => sent.value('absent').asString(),
      () => only(sent).asString(),
      () => inner[0].asInteger(),
      () => only(inner[1]).asString(),
      () => sent.strictly((r) => 0),
    ];
    final refusals = [
      for (final read in reads)
        _refusal(
          () => keepingCheckedJsonPaths(const Refusal.of(_Part.hash), read),
        ),
    ];
    expect(refusals, everyElement(isNotNull));
    expect(refusals.where((r) => r!.contains(_sent)), isEmpty);
  });
}
