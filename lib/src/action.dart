import 'package:checked_json/checked_json.dart';
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart';
import 'package:is_file_request_vocabulary/is_file_request_vocabulary.dart';
import 'package:is_model_vocabulary/is_model_vocabulary.dart' show ModelOutput;
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show EntryId;
import 'package:is_outcome_vocabulary/is_outcome_vocabulary.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart';
import 'package:is_relative_path_vocabulary/is_relative_path_vocabulary.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';

import 'model_request_entry_id.dart';

/// An action an agent loop may propose, with its input, giving back [O]
/// when it runs.
///
/// A closed set: [ReadAction], [ReadBytesAction], [WriteAction],
/// [RunAction], [MakeWebRequestsAction], [FetchAction], [PostAction],
/// [PostApprovalCardAction], [ChangeClosedApprovalCardAction] and
/// [AskTheModelAction]. Each case carries its own input, so an action cannot
/// be built with an input of another case's type.
///
/// A model call is one too, [AskTheModelAction]: the model is outside the
/// station, so the case's words leave the machine with every call.
sealed class Action<O extends Object> implements ReadOfAction {
  const Action._();

  /// The action [json] holds, as [toJson] wrote it, or [NotAnAction] with
  /// why it is not one; never a throw. Reads only `action`, `executable`
  /// and `input`, so a caller that writes an action inside a record of its
  /// own checks its own keys.
  ///
  /// `executable` is there for [ActionCase.run] and only for it.
  static ReadOfAction read(JsonObject json) {
    try {
      final actionCase = json.oneOf(_caseKey, ActionCase.values, (c) => c.wire);
      final hasExecutable = json.has(_executableKey);
      if (hasExecutable != (actionCase == ActionCase.run)) {
        return const NotAnAction(
          '`executable` is there for `run` and only for it',
        );
      }
      final input = json.value(_inputKey);
      return switch (actionCase) {
        ActionCase.read => ReadAction(_relativePath(input)),
        ActionCase.readBytes => ReadBytesAction(_relativePath(input)),
        ActionCase.write => WriteAction(FileText.fromJson(input.asObject())),
        ActionCase.run => RunAction(
          ProgramName.fromJson(json.value(_executableKey)),
          Args.fromJson(input),
        ),
        ActionCase.makeWebRequests => MakeWebRequestsAction(
          ChangingRequests.fromJson(input),
        ),
        ActionCase.fetch => FetchAction(WebFetch.fromJson(input)),
        ActionCase.post => PostAction(decodePostContent(input)),
        ActionCase.postApprovalCard => input.asObject().strictly(
          (r) => PostApprovalCardAction(
            deniedProposal: r.parsed(
              _deniedProposalKey,
              EntryId.parse,
              _anEntryId,
            ),
            why: decodePostText(r.value(_whyKey)),
          ),
        ),
        ActionCase.changeClosedApprovalCard => input.asObject().strictly(
          (r) => ChangeClosedApprovalCardAction(
            cardProposal: r.parsed(_cardProposalKey, EntryId.parse, _anEntryId),
          ),
        ),
        ActionCase.askTheModel => AskTheModelAction(
          ModelRequestEntryId.fromJson(input),
        ),
      };
    } on FormatException catch (e) {
      return NotAnAction(e.message);
    }
  }

  /// Which case this is, as its wire name.
  ActionCase get actionCase;

  /// This action on the wire: `{"action": <case>, "input": <input>}`, with
  /// `"executable": <program>` beside them for [RunAction]. Every input
  /// refuses text JSON may not carry when it is built, so this throws, a
  /// [JsonFieldException], only for an action past checked_json's limits on
  /// size.
  JsonObject toJson() => JsonObject.of({
    _caseKey: actionCase.wire,
    if (this case RunAction(:final program)) _executableKey: program.toJson(),
    _inputKey: _inputToJson(),
  });

  /// [outcome] on the wire, its output written by this action's case.
  /// A [JsonFieldException] when its why or output holds what JSON may not
  /// carry, as [Outcome.toJson] says.
  JsonObject outcomeToJson(Outcome<O> outcome) => outcome.toJson(_outputToJson);

  /// [json], as [outcomeToJson] wrote it, read back. A [FormatException],
  /// a [JsonFieldException] at the field's path where the reader gives
  /// one, for what is not this case's outcome.
  Outcome<O> outcomeFromJson(JsonValue json) =>
      Outcome.fromJson(json, _outputFromJson);

  /// [f] given this action with its own output type, so a caller holding an
  /// `Action<Object>` can carry it out typed.
  T open<T>(T Function<O2 extends Object>(Action<O2> action) f) => f<O>(this);

  Object? _inputToJson();
  Object? _outputToJson(O output);
  O _outputFromJson(JsonValue json);
}

/// The wire name of each [Action] case.
enum ActionCase {
  read('read'),
  readBytes('read-bytes'),
  write('write'),
  run('run'),
  makeWebRequests('make-web-requests'),
  fetch('fetch'),
  post('post-to-trajectory-conversation'),
  postApprovalCard('post-approval-card'),
  changeClosedApprovalCard('change-closed-approval-card'),
  askTheModel('model');

  const ActionCase(this.wire);

  /// [raw] as a case, or null when no case has that wire name.
  static ActionCase? parse(String raw) {
    for (final c in values) {
      if (c.wire == raw) return c;
    }
    return null;
  }

  final String wire;
}

const _caseKey = 'action';
const _executableKey = 'executable';
const _inputKey = 'input';
const _deniedProposalKey = 'deniedProposal';
const _whyKey = 'why';
const _cardProposalKey = 'cardProposal';

const _anEntryId = WantedPhrase('an entry id');

/// What reading an action came to: an [Action], or [NotAnAction] with why.
sealed class ReadOfAction {}

/// JSON that is not an [Action], because [why]: no case has that name, an
/// `executable` is missing or misplaced, or the input is not that case's.
final class NotAnAction implements ReadOfAction {
  const NotAnAction(this.why);

  final String why;
}

/// [json] as a relative path, or a [JsonFieldException] at its path.
RelativePath _relativePath(JsonValue json) =>
    json.asParsed(RelativePath.parse, _aRelativePath);

const _aRelativePath = WantedPhrase('a normalised relative path');

/// Reads the file at [path] under the file driver's root.
final class ReadAction extends Action<ReadResult> {
  const ReadAction(this.path) : super._();

  final RelativePath path;

  @override
  ActionCase get actionCase => ActionCase.read;

  @override
  Object? _inputToJson() => path.toJson();

  @override
  Object? _outputToJson(ReadResult output) => output.toJson();

  @override
  ReadResult _outputFromJson(JsonValue json) =>
      ReadResult.fromJson(json.asObject());
}

/// Reads the exact bytes of the file at [path] under the file driver's
/// root, such as a .docx's zip. Every byte returned goes into the logbook,
/// so the driver refuses a file over its size limit.
final class ReadBytesAction extends Action<BytesReadResult> {
  const ReadBytesAction(this.path) : super._();

  final RelativePath path;

  @override
  ActionCase get actionCase => ActionCase.readBytes;

  @override
  Object? _inputToJson() => path.toJson();

  @override
  Object? _outputToJson(BytesReadResult output) => output.toJson();

  @override
  BytesReadResult _outputFromJson(JsonValue json) =>
      BytesReadResult.fromJson(json.asObject());
}

/// Writes [file], creating its folder.
final class WriteAction extends Action<Wrote> {
  const WriteAction(this.file) : super._();

  final FileText file;

  @override
  ActionCase get actionCase => ActionCase.write;

  @override
  Object? _inputToJson() => file.toJson();

  @override
  Object? _outputToJson(Wrote output) => output.toJson();

  @override
  Wrote _outputFromJson(JsonValue json) => Wrote.fromJson(json.asObject());
}

/// Starts [program], such as `git`, as a process with [args]; it reaches
/// whatever the process can.
final class RunAction extends Action<RunResult> {
  const RunAction(this.program, this.args) : super._();

  final ProgramName program;
  final Args args;

  @override
  ActionCase get actionCase => ActionCase.run;

  @override
  Object? _inputToJson() => args.toJson();

  @override
  Object? _outputToJson(RunResult output) => output.toJson();

  @override
  RunResult _outputFromJson(JsonValue json) => RunResult.fromJson(json);
}

/// Makes [requests] to the web, exactly these, in order, each to its origin
/// as its account: what the tool that proposed them built.
///
/// The flight director decides the exact requests, so the decision is
/// about exactly what will be sent and can refuse any of it before a byte
/// leaves. It checks where a body goes, never what it says. A request
/// carries no headers, only a body with its content type. The web driver
/// sends them in order and stops at the first that fails, without
/// retrying.
final class MakeWebRequestsAction extends Action<List<WebResponse>> {
  const MakeWebRequestsAction(this.requests) : super._();

  final ChangingRequests requests;

  @override
  ActionCase get actionCase => ActionCase.makeWebRequests;

  @override
  Object? _inputToJson() => requests.toJson();

  @override
  Object? _outputToJson(List<WebResponse> output) => [
    for (final r in output) encodeWebResponse(r),
  ];

  @override
  List<WebResponse> _outputFromJson(JsonValue json) => [
    for (final r in json.asList()) decodeWebResponse(r),
  ];
}

/// Fetches [fetch] from a site, through the account it names, with a GET
/// that sends no body and no headers. It keeps the response's body as
/// [WebFetch.keep] asks, a document's bytes or a listing's text, or, made
/// with [WebFetch.toFile], saves it to a file named by its sha256.
///
/// Nothing is drawn from the logbook, since nothing is sent but the
/// address. The path is decided as written, so what the model chose for it
/// reaches only the origin the rules grant with that account. Every byte
/// kept goes into the logbook in the outcome; a saved body stays in its
/// file, and the outcome names it.
final class FetchAction extends Action<WebResponse> {
  const FetchAction(this.fetch) : super._();

  final WebFetch fetch;

  @override
  ActionCase get actionCase => ActionCase.fetch;

  @override
  Object? _inputToJson() => fetch.toJson();

  @override
  Object? _outputToJson(WebResponse output) => encodeWebResponse(output);

  @override
  WebResponse _outputFromJson(JsonValue json) => decodeWebResponse(json);
}

/// Posts [content] into the trajectory's conversation, the one its starting
/// message came from, and nowhere else, as the account the flight director
/// chose.
///
/// The model gives the content alone. Where it goes and as whom are the
/// flight director's grant. The outcome is each [PostedMessage], answering
/// the granted endpoint, so the conversation the logbook records is the
/// grant's.
final class PostAction extends Action<List<PostedMessage>> {
  const PostAction(this.content) : super._();

  final PostContent content;

  @override
  ActionCase get actionCase => ActionCase.post;

  @override
  Object? _inputToJson() => encodePostContent(content);

  @override
  Object? _outputToJson(List<PostedMessage> output) =>
      _postedMessagesToJson(output);

  @override
  List<PostedMessage> _outputFromJson(JsonValue json) =>
      _postedMessagesFromJson(json);
}

/// Posts a card into the trajectory's conversation that asks a person to
/// approve the action proposed at [deniedProposal], which the flight
/// director denied because it waits on that person.
///
/// The agent gives only [why]. What the action does, and the action itself,
/// are the flight director's to write on the card from the denied proposal,
/// so the agent can't word what the person relies on. Whether
/// [deniedProposal] names such a proposal, on this trajectory, is the flight
/// director's to check: an id says nothing about its entry.
final class PostApprovalCardAction extends Action<List<PostedMessage>> {
  const PostApprovalCardAction({
    required this.deniedProposal,
    required this.why,
  }) : super._();

  /// The entry that proposed the denied action, not the entry that denied it.
  final EntryId deniedProposal;

  /// Why the agent asks, in its own words, shown on the card as the agent's.
  final PostText why;

  @override
  ActionCase get actionCase => ActionCase.postApprovalCard;

  @override
  Object? _inputToJson() => JsonObject.of({
    _deniedProposalKey: deniedProposal.hex,
    _whyKey: encodePostText(why),
  });

  @override
  Object? _outputToJson(List<PostedMessage> output) =>
      _postedMessagesToJson(output);

  @override
  List<PostedMessage> _outputFromJson(JsonValue json) =>
      _postedMessagesFromJson(json);
}

/// Changes the approval card proposed at [cardProposal], once it has closed,
/// for everyone who can see it: its buttons go and how it closed is shown.
///
/// The agent loop proposes this for itself, and it holds nothing but which
/// card. What the changed card says, and which message is changed, are the
/// flight director's to fill in from its own records. Whether
/// [cardProposal] names a card on this trajectory, posted and now closed, is
/// the flight director's to check: an id says nothing about its entry. The
/// outcome is the changed message, as a [PostedMessage].
final class ChangeClosedApprovalCardAction extends Action<List<PostedMessage>> {
  const ChangeClosedApprovalCardAction({required this.cardProposal})
    : super._();

  /// The entry that proposed the card, a [PostApprovalCardAction], not the
  /// denied proposal the card asks about.
  final EntryId cardProposal;

  @override
  ActionCase get actionCase => ActionCase.changeClosedApprovalCard;

  @override
  Object? _inputToJson() => JsonObject.of({_cardProposalKey: cardProposal.hex});

  @override
  Object? _outputToJson(List<PostedMessage> output) =>
      _postedMessagesToJson(output);

  @override
  List<PostedMessage> _outputFromJson(JsonValue json) =>
      _postedMessagesFromJson(json);
}

Object? _postedMessagesToJson(List<PostedMessage> messages) => [
  for (final message in messages) encodePostedMessage(message),
];

List<PostedMessage> _postedMessagesFromJson(JsonValue json) => [
  for (final message in json.asList()) decodePostedMessage(message),
];

/// Asks the model, through the model driver, with the system prompt and
/// request the model-request entry at [requestEntry] holds.
///
/// The loop proposes this for itself rather than drawing it from an intent
/// in the model's output: the loop holds no account and has no network, so
/// this is its only way to reach the model. It names no
/// account, model or effort; those are the flight director's to grant. The
/// whole [ModelOutput] is the outcome, written once.
final class AskTheModelAction extends Action<ModelOutput> {
  const AskTheModelAction(this.requestEntry) : super._();

  final ModelRequestEntryId requestEntry;

  @override
  ActionCase get actionCase => ActionCase.askTheModel;

  @override
  Object? _inputToJson() => requestEntry.toJson();

  @override
  Object? _outputToJson(ModelOutput output) => output.toJson();

  @override
  ModelOutput _outputFromJson(JsonValue json) => ModelOutput.fromJson(json);
}
