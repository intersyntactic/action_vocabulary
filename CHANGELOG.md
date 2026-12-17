# Changelog

## 0.1.0

- `Action<O>`, a sealed set of the actions an agent loop may propose, each
  case carrying its own input and giving back its own output: `ReadAction`,
  `ReadBytesAction`, `WriteAction`, `RunAction`, `MakeWebRequestsAction`,
  `FetchAction`, `PostAction` and `AskTheModelAction`. Moved from
  `is_agent_loop_entries`, without `reach`: what an action would do to
  the world is the flight rules' to say.
- `ActionCase`, the wire name of each case.
- `Action.toJson` and `Action.read`, which gives back an `Action` or
  `NotAnAction` and never throws; `Action.open` to carry an
  `Action<Object>` out typed; `outcomeToJson` and `outcomeFromJson`.
- `ModelRequestEntryId`, moved from `is_flight_rules`.
- Depends on `is_file_request_vocabulary` ^0.7.0, whose text read result
  carries `charactersReplaced`.
