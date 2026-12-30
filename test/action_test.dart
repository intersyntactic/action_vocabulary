import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart';
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart';
import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_node_vocabulary/testing.dart';
import 'package:is_outcome_vocabulary/is_outcome_vocabulary.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';
import 'package:test/test.dart';

final hart = Account.parse('hart-bot')!;
final teams = Origin.parse('https://smba.trafficmanager.net')!;
final conversation = WebPath.parse('/v3/conversations/c/activities')!;

/// A POST of the Teams message [text] to [conversation] as [hart], as a tool
/// builds one.
ProposedRequest teamsPost(String text) => ProposedRequest.change(
  teams,
  method: ChangingMethod.post,
  path: conversation,
  account: hart,
  body: TextRequestBody.of(
    jsonEncode({'type': 'message', 'text': text}),
    ContentType.json,
  )!,
);

final git = ProgramName.parse('git')!;
final aWrite = WriteAction(FileText(RelativePath('a'), 'x'));
final aPost = PostAction(PostContent(text: PostText.parse('done')!));
final aCard = PostApprovalCardAction(
  deniedProposal: fixtureEntryId('the denied proposal'),
  why: PostText.parse('so I can answer the customer')!,
);

final aChange = ChangeClosedApprovalCardAction(
  cardProposal: fixtureEntryId('the card'),
);

/// One action of every case.
final _each = <Action<Object>>[
  ReadAction(RelativePath('a.dart')),
  ReadBytesAction(RelativePath('a.docx')),
  aWrite,
  RunAction(git, Args.parse(['status'])!),
  MakeWebRequestsAction(ChangingRequests.of([teamsPost('hi')])!),
  FetchAction(WebFetch(teams, keep: BodyToKeep.text, account: hart)),
  AskTheModelAction(
    ModelRequestEntryId(request: fixtureEntryId('the request')),
  ),
  aPost,
  aCard,
  aChange,
];

/// [json] as wire text read back, as a reader on the other side of the
/// logbook gets it.
JsonObject _onTheWire(Object? json) => JsonObject.decode(jsonEncode(json));

/// What [Action.read] makes of [json].
ReadOfAction _read(Object? json) => Action.read(_onTheWire(json));

/// [action] as the plain map its JSON decodes to.
Map<String, Object?> jsonOf(Action<Object> action) =>
    switch (jsonDecode(jsonEncode(action.toJson()))) {
      final Map<String, Object?> map => map,
      _ => fail('an action is an object'),
    };

/// Why [json] is not an action; fails the test when it is one.
String _why(Object? json) => switch (_read(json)) {
  NotAnAction(:final why) => why,
  Action() => fail('read as an action: $json'),
};

/// What [action] refuses [json] as an outcome with, or `read`.
String _refusal(Action<Object> action, String json) {
  try {
    action.outcomeFromJson(JsonValue.decode(json));
  } on FormatException catch (e) {
    return e.message;
  }
  return 'read';
}

void main() {
  test('every case goes to the wire and back as the same action', () {
    expect(
      {for (final a in _each) a.actionCase},
      ActionCase.values.toSet(),
      reason: 'one of every case',
    );
    for (final a in _each) {
      final written = jsonEncode(a.toJson());
      final back = switch (Action.read(JsonObject.decode(written))) {
        final Action<Object> action => action,
        NotAnAction(:final why) => fail('$written not an action: $why'),
      };
      expect(back.runtimeType, a.runtimeType);
      expect(jsonEncode(back.toJson()), written);
    }
  });

  test('an action is written as its case, its input, and for run only its '
      'executable', () {
    expect(
      jsonEncode(ReadAction(RelativePath('a.dart')).toJson()),
      '{"action":"read","input":"a.dart"}',
    );
    expect(
      jsonEncode(
        AskTheModelAction(
          ModelRequestEntryId(request: fixtureEntryId('the request')),
        ).toJson(),
      ),
      '{"action":"model","input":{"request":'
      '"${fixtureEntryId('the request').hex}"}}',
    );
    final run = RunAction(git, Args.parse(['status'])!).toJson();
    expect(run.string('action'), 'run');
    expect(run.string('executable'), 'git');
    expect(
      [for (final a in _each) a.toJson().has('executable')],
      [for (final a in _each) a is RunAction],
    );
  });

  test('text JSON may not carry is refused when any other input is built', () {
    for (final bad in ['a\u{d800}', 'a\u{fffe}', 'a\u{fdd0}', 'a\u{1ffff}']) {
      expect(
        [
          RelativePath.parse(bad),
          ProgramName.parse(bad),
          Args.parse([bad]),
          TextStdin.parse(bad),
          PostText.parse(bad),
          Account.parse(bad),
          Origin.parse('https://$bad.com'),
          WebPath.parse('/$bad'),
          ContentType.parse('text/$bad'),
          TextRequestBody.of(bad, ContentType.textPlain),
        ],
        everyElement(isNull),
        reason: bad.codeUnits.toString(),
      );
    }
  });

  test('the wire names of the cases', () {
    expect(
      [for (final c in ActionCase.values) c.wire],
      [
        'read',
        'read-bytes',
        'write',
        'run',
        'make-web-requests',
        'fetch',
        'post-to-trajectory-conversation',
        'post-approval-card',
        'change-closed-approval-card',
        'model',
      ],
    );
    for (final c in ActionCase.values) {
      expect(ActionCase.parse(c.wire), c);
    }
    expect(ActionCase.parse('readBytes'), isNull);
  });

  test('read ignores keys beside its own, which are its caller\'s', () {
    expect(
      _read({
        'place': [1, 0, 0],
        'action': 'read',
        'input': 'a.dart',
      }),
      isA<ReadAction>(),
    );
  });

  test('open hands the action over with its own output type', () {
    final Action<Object> action = switch (_read(aWrite.toJson())) {
      final Action<Object> action => action,
      NotAnAction(:final why) => fail(why),
    };
    expect(action.open(<O extends Object>(_) => O), Wrote);
  });

  test('run reads by its executable, which no other case has', () {
    expect(
      _read({
        'action': 'run',
        'executable': 'dart',
        'input': {
          'args': ['--version'],
        },
      }),
      isA<RunAction>().having(
        (a) => a.program,
        'program',
        ProgramName.parse('dart'),
      ),
    );
    for (final (json, reason) in [
      (
        {
          'action': 'run',
          'input': {
            'args': ['--version'],
          },
        },
        'run without an executable',
      ),
      (
        {
          'action': 'run',
          'executable': 'dart',
          'input': ['--version'],
        },
        'args not as Args writes them',
      ),
      (
        {
          'action': 'run',
          'executable': 7,
          'input': {
            'args': ['--version'],
          },
        },
        'an executable that is not a name',
      ),
      (
        {'action': 'read', 'executable': 'dart', 'input': 'a.dart'},
        'only run names an executable',
      ),
      (
        {
          'action': 'start',
          'executable': 'dart',
          'input': {
            'args': ['--version'],
          },
        },
        '`start` is not an action',
      ),
    ]) {
      expect(_read(json), isA<NotAnAction>(), reason: reason);
    }
  });

  test('what is not an action says why, never quoting what it was given', () {
    final refusals = [
      for (final json in <Object?>[
        {'input': 'a.dart'},
        {'action': 'marker-SENTINEL', 'input': 'a.dart'},
        {'action': 'read'},
        {
          'action': 'read',
          'input': {'marker-SENTINEL': 1},
        },
        {'action': 'read', 'input': 7},
        {'program': 'read', 'input': 'a.dart'},
      ])
        _why(json),
    ];
    expect(refusals, everyElement(isNot(contains('SENTINEL'))));
    expect(refusals[3], contains('`input`'));
  });

  test('a fetch carrying a body or headers is not an action, not stripped', () {
    final fetch = {
      'origin': '$teams',
      'path': '/x',
      'account': 'hart-bot',
      'keep': 'text',
    };
    expect(_read({'action': 'fetch', 'input': fetch}), isA<FetchAction>());
    for (final extra in [
      {'body': 'case words'},
      {'headers': <String, String>{}},
      {'keep': 'everything'},
      {'path': '//evil.example/x'},
      {'path': '/a/../b'},
      {'origin': 'ftp://marker-SENTINEL.example'},
      {'origin': 7},
      {'path': 'marker-SENTINEL-no-slash'},
    ]) {
      final why = _why({
        'action': 'fetch',
        'input': {...fetch, ...extra},
      });
      expect(why, contains('input'), reason: '$extra');
      expect(why, isNot(contains('SENTINEL')), reason: '$extra');
    }
  });

  test('a GET, any headers, a granted redirect rule, or no requests at all '
      'is not an action to make web requests', () {
    final post = encodeProposedRequest(teamsPost('hi'));
    if (post is! Map<String, Object?>) fail('a request is an object');
    for (final input in <Object?>[
      [
        encodeProposedRequest(
          ProposedRequest.get(teams, path: conversation, account: hart),
        ),
      ],
      [
        {
          ...post,
          'headers': {'authorization': 'Bearer x'},
        },
      ],
      <Object?>[],
      post,
      [
        {
          ...post,
          'redirects': {'rule': 'none'},
        },
      ],
    ]) {
      expect(
        _why({'action': 'make-web-requests', 'input': input}),
        contains('input'),
        reason: '$input',
      );
    }
    expect(
      _read({
        'action': 'make-web-requests',
        'input': [post],
      }),
      isA<MakeWebRequestsAction>().having(
        (a) => switch (a.requests.requests.single.body) {
          TextRequestBody(:final text) => text,
          BuiltFile() || null => null,
        },
        'body',
        jsonEncode({'type': 'message', 'text': 'hi'}),
      ),
    );
  });

  test('a model call names only its request, read strictly', () {
    final input = {'request': fixtureEntryId('the request').hex};
    expect(
      _read({'action': 'model', 'input': input}),
      isA<AskTheModelAction>().having(
        (a) => a.requestEntry,
        'requestEntry',
        ModelRequestEntryId(request: fixtureEntryId('the request')),
      ),
    );
    for (final bad in <Object?>[
      {...input, 'request': 'nope'},
      {...input, 'body': 'words of its own'},
      {...input, 'account': 'nick-claude-team', 'model': 'claude-opus-5-5'},
      {...input, 'effort': 'high'},
      <String, Object?>{},
      input['request'],
    ]) {
      expect(
        _read({'action': 'model', 'input': bad}),
        isA<NotAnAction>(),
        reason: '$bad',
      );
    }
  });

  test('an approval card holds the denied proposal and why, and nothing '
      'else', () {
    final input = {
      'deniedProposal': fixtureEntryId('the denied proposal').hex,
      'why': 'so I can answer the customer',
    };
    expect(
      jsonEncode(aCard.toJson()),
      jsonEncode({'action': 'post-approval-card', 'input': input}),
    );
    expect(
      _read({'action': 'post-approval-card', 'input': input}),
      isA<PostApprovalCardAction>()
          .having(
            (a) => a.deniedProposal,
            'deniedProposal',
            aCard.deniedProposal,
          )
          .having((a) => a.why, 'why', aCard.why),
    );
    for (final bad in <Object?>[
      {...input, 'whatItDoes': 'marker-SENTINEL'},
      {...input, 'change': 'marker-SENTINEL'},
      {...input, 'text': 'marker-SENTINEL'},
      {...input, 'deniedProposal': 'marker-SENTINEL'},
      {...input, 'why': ''},
      {...input, 'why': ' \n\u200b'},
      {...input, 'why': 7},
      {'why': input['why']},
      {'deniedProposal': input['deniedProposal']},
      input['deniedProposal'],
    ]) {
      final why = _why({'action': 'post-approval-card', 'input': bad});
      expect(why, contains('input'), reason: '$bad');
      expect(why, isNot(contains('SENTINEL')), reason: '$bad');
    }
  });

  test('a change to a closed card holds the card\'s proposal and nothing '
      'else', () {
    final input = {'cardProposal': fixtureEntryId('the card').hex};
    expect(
      jsonEncode(aChange.toJson()),
      jsonEncode({'action': 'change-closed-approval-card', 'input': input}),
    );
    expect(
      _read({'action': 'change-closed-approval-card', 'input': input}),
      isA<ChangeClosedApprovalCardAction>().having(
        (a) => a.cardProposal,
        'cardProposal',
        aChange.cardProposal,
      ),
    );
    for (final bad in <Object?>[
      {...input, 'result': 'marker-SENTINEL'},
      {...input, 'message': 'marker-SENTINEL'},
      {...input, 'why': 'marker-SENTINEL'},
      {...input, 'deniedProposal': fixtureEntryId('the denied proposal').hex},
      {'cardProposal': 'marker-SENTINEL'},
      {'cardProposal': 7},
      {'cardProposal': null},
      <String, Object?>{},
      input['cardProposal'],
    ]) {
      final why = _why({'action': 'change-closed-approval-card', 'input': bad});
      expect(why, contains('input'), reason: '$bad');
      expect(why, isNot(contains('SENTINEL')), reason: '$bad');
    }
  });

  test('an approval card and a change to one never read as each other', () {
    expect(
      _read({...jsonOf(aCard), 'action': 'change-closed-approval-card'}),
      isA<NotAnAction>(),
    );
    expect(
      _read({...jsonOf(aChange), 'action': 'post-approval-card'}),
      isA<NotAnAction>(),
    );
  });

  test('an approval card and a post never read as each other', () {
    expect(
      _read({...jsonOf(aCard), 'action': 'post-to-trajectory-conversation'}),
      isA<NotAnAction>(),
    );
    expect(
      _read({...jsonOf(aPost), 'action': 'post-approval-card'}),
      isA<NotAnAction>(),
    );
  });

  test('an outcome reads back by the action that was proposed', () {
    for (final outcome in <Outcome<Wrote>>[
      const Ran(Wrote(replaced: true)),
      const NothingRan('denied'),
      const StoppedPartway(why: 'disk full', done: null),
      const StoppedPartway(why: 'disk full', done: Wrote(replaced: false)),
    ]) {
      final written = jsonEncode(aWrite.outcomeToJson(outcome));
      expect(
        jsonEncode(
          aWrite.outcomeToJson(
            aWrite.outcomeFromJson(JsonValue.decode(written)),
          ),
        ),
        written,
      );
    }
    expect(_refusal(aWrite, '{"kind":"maybe"}'), isNot('read'));
  });

  test('a text read keeps whether characters were replaced', () {
    final read = ReadAction(RelativePath('a.txt'));
    for (final text in ['plain', 'has \uFFFE in it']) {
      final outcome = Ran<ReadResult>(
        ReadText.replacingNonInterchangeCharacters(text),
      );
      final written = jsonEncode(read.outcomeToJson(outcome));
      final back = switch (read.outcomeFromJson(JsonValue.decode(written))) {
        Ran(output: final ReadText t) => t,
        _ => fail('not a text read: $written'),
      };
      expect(back.charactersReplaced, text != 'plain');
      expect(jsonEncode(read.outcomeToJson(Ran(back))), written);
    }
    expect(
      _refusal(read, '{"kind":"ran","output":{"kind":"text","text":"x"}}'),
      isNot('read'),
      reason: 'charactersReplaced is required',
    );
  });

  test('a bad output is refused at its path', () {
    expect(
      [
        _refusal(aWrite, '{"kind":"ran","output":7}'),
        _refusal(
          aWrite,
          '{"kind":"stoppedPartway","why":"disk full","done":7}',
        ),
        _refusal(aWrite, '{"kind":"ran","output":{"replaced":7}}'),
        _refusal(
          RunAction(git, Args.parse([])!),
          '{"kind":"ran","output":{"kind":"exited","exitCode":"x",'
          '"stdout":"","stderr":""}}',
        ),
        _refusal(aPost, '{"kind":"ran","output":[{}]}'),
      ],
      [
        startsWith('`output`'),
        startsWith('`done`'),
        startsWith('`output.replaced`'),
        startsWith('`output.exitCode`'),
        startsWith('`output[0]'),
      ],
    );
  });

  test('a posted message to any well-formed platform reads back', () {
    final posted = PostedMessage.answering(
      PostEndpoint.of(PlatformName.parse('test-chat')!, {
        PinName.parse('to')!: '61400000000',
      })!,
      ServerAssignedMessageId.parse('wamid.HBgLNjE0MDAwMDAwMDAV')!,
    );
    final written = jsonEncode(aPost.outcomeToJson(Ran([posted])));
    for (final action in <Action<List<PostedMessage>>>[aCard, aChange]) {
      expect(jsonEncode(action.outcomeToJson(Ran([posted]))), written);
      expect(
        switch (action.outcomeFromJson(JsonValue.decode(written))) {
          Ran(:final output) => output,
          NothingRan() || StoppedPartway() => null,
        },
        [posted],
      );
    }
    expect(written, contains('"platform":"test-chat"'));
    expect(
      switch (aPost.outcomeFromJson(JsonValue.decode(written))) {
        Ran(:final output) => output,
        NothingRan() || StoppedPartway() => null,
      },
      [posted],
    );

    final malformedPlatform = _refusal(
      aPost,
      written.replaceFirst('"platform":"test-chat"', '"platform":"Test_Chat"'),
    );
    expect(malformedPlatform, startsWith('`output[0]'));
    expect(malformedPlatform, isNot(contains('Test_Chat')));
  });
}
