import 'package:checked_json/checked_json.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart';

/// A model call a loop proposes: the model-request entry, written on its
/// trajectory's chain before this, that holds exactly what is sent. What it
/// goes out as is the flight director's to grant.
final class ModelRequestEntryId {
  const ModelRequestEntryId({required this.request});

  /// [json] read back as [toJson] wrote it: an object with `request` and
  /// nothing else. A [JsonFieldException] at [json]'s path otherwise.
  factory ModelRequestEntryId.fromJson(JsonValue json) =>
      json.asObject().strictly(
        (r) => ModelRequestEntryId(
          request: r.parsed('request', EntryId.parse, _anEntryId),
        ),
      );

  /// The model-request entry.
  final EntryId request;

  JsonObject toJson() => JsonObject.of({'request': request.hex});

  @override
  bool operator ==(Object other) =>
      other is ModelRequestEntryId && other.request == request;

  @override
  int get hashCode => request.hashCode;
}

const _anEntryId = WantedPhrase('an entry id');
