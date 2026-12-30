# is_action_vocabulary

The actions an agent loop may propose, as one sealed type, `Action<O>`,
whose cases each carry their own input and give back their own output `O`:

| Case | Wire name | Input | Output |
| --- | --- | --- | --- |
| `ReadAction` | `read` | `RelativePath` | `ReadResult` |
| `ReadBytesAction` | `read-bytes` | `RelativePath` | `BytesReadResult` |
| `WriteAction` | `write` | `FileText` | `Wrote` |
| `RunAction` | `run` | `ProgramName`, `Args` | `RunResult` |
| `MakeWebRequestsAction` | `make-web-requests` | `ChangingRequests` | `List<WebResponse>` |
| `FetchAction` | `fetch` | `WebFetch` | `WebResponse` |
| `PostAction` | `post-to-trajectory-conversation` | `PostContent` | `List<PostedMessage>` |
| `PostApprovalCardAction` | `post-approval-card` | the denied proposal's `EntryId`, `PostText` | `List<PostedMessage>` |
| `ChangeClosedApprovalCardAction` | `change-closed-approval-card` | the card's own proposal's `EntryId` | `List<PostedMessage>` |
| `AskTheModelAction` | `model` | `ModelRequestEntryId` | `ModelOutput` |

Because the input is a field of its case, an action with the wrong input
does not compile. Because the output is the type parameter, a caller that
carries an action out gets the right output type: a caller holding an
`Action<Object>` hands it to `action.open(<O extends Object>(Action<O> a) =>
...)` and gets it back with its own `O`.

No one program writes these, so this is a vocabulary: the agent loop
proposes an action, the flight director decides it, and a driver carries
an allowed one out. What an action would do to the world, for the flight
director to decide, is the flight rules' business, so
this package does not depend on them.

## On the wire

An action is `{"action": <wire name>, "input": <input>}`, with
`"executable": <program name>` beside them for `run` and only for `run`.
`action.toJson()` writes it; `Action.read(json)` reads those three keys and
ignores the rest, so a caller that writes an action inside a record of its
own (a proposal's `place`) checks its own keys. `Action.read` never throws:
it gives back the `Action`, or `NotAnAction` saying why, its refusal naming
the field (`input.origin`) and never quoting what the sender wrote.

What became of an action is an `Outcome<O>` from
[is_outcome_vocabulary](https://pub.dev/packages/is_outcome_vocabulary).
`action.outcomeToJson(outcome)` writes it with that case's output, and
`action.outcomeFromJson(json)` reads it back as that case's output.

It holds types and does nothing, and depends only on other vocabularies and
[checked_json](https://pub.dev/packages/checked_json).
