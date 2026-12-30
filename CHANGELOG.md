# Changelog

## 0.6.0

- Requires `is_conversation_vocabulary` ^0.17.0,
  `is_file_request_vocabulary` ^0.10.0, `is_model_vocabulary` ^0.11.1,
  `is_outcome_vocabulary` ^0.6.0, `is_program_request_vocabulary` ^0.9.0
  and `is_web_request_vocabulary` ^0.15.0. A caller moves to all six with
  this release.
- An outcome's `WhatWouldFixIt` can be `getApproval`, as outcome 0.6.0
  says: a person's approval is needed, then the action proposed again.
- **`PostApprovalCardAction`** (wire `post-approval-card`), a new case of
  the sealed `Action`: posts a card asking a person to approve an action the
  flight director denied. It holds the denied proposal's `EntryId` and `why`,
  the agent's own words, and refuses anything else, so the agent never words
  what the card says the action does. Its outcome is a `PostAction`'s.
- **`ChangeClosedApprovalCardAction`** (wire `change-closed-approval-card`),
  a new case of the sealed `Action`: changes an approval card that has
  closed, so its buttons go and how it closed is shown. It holds only the
  `EntryId` of the card's own proposal and refuses anything else. Its
  outcome is a `PostAction`'s.
- Carries 0.4.1's changes forward onto 0.5.0's post outcomes, so one
  version has both.
- On the wire, a run's `stdin` is an object with a `kind` (none, text, or
  a fetched file named by its sha256), and its result carries `output` in
  place of `stdout` and `stderr`, with new results for a built file, a
  text window and a program's refusal, as program_request 0.8.1 says. A
  built file's result records its content type, which 0.8.0 can't read.
- A web request's body is text or a built file, as web_request 0.14.0
  says. Text a body could not carry as JSON is refused when it is built,
  so `Action.toJson` throws only for an action past checked_json's limits
  on size.
- A fetch may save the response's body to a file in place of keeping it
  (`WebFetch.toFile`, on the wire `keepTo: "fileByHash"`); its outcome
  names the file by its sha256.

## 0.5.0

- Requires `is_conversation_vocabulary` ^0.16.0, where posts are drawn
  under a post shape and a platform is any well-formed `PlatformName`. A
  caller moves to it with this release.
- On the wire, a post's outcome is a list of `{"to": {"platform": …,
  "pinned": {…}}, "id": …}`, one per message posted, in place of the old
  per-case `PostedMessage` forms, which are now read as malformed. What a
  post action carries, its `PostContent`, is unchanged.
- A post's outcome reads back for any well-formed platform name, not only
  the ones the core once listed; a malformed one is refused.

## 0.4.0

- Requires `is_web_request_vocabulary` ^0.13.0, `is_conversation_vocabulary`
  ^0.14.0 and `is_model_vocabulary` ^0.10.0, which take `Account` from
  `is_account_vocabulary` in place of `SignIn`. A caller moves to all three
  with this release.
- On the wire, a web request's or a fetch's `signIn` is now `account`. An
  action still writing `signIn` is read as `NotAnAction`. Which names an
  account may have is unchanged.

## 0.3.0

- Requires `is_file_request_vocabulary` ^0.9.0, which takes
  `is_trajectory_os_user_vocabulary` ^0.4.0, where a numbered suit's name
  starts with its agency. A caller moves to both with this release.
- No action carries a suit, so what is written, and what `Action.read`
  accepts, is unchanged.

## 0.2.0

- Requires `is_program_request_vocabulary` ^0.7.0, where `Args.parse`
  replaces the `Args` constructor, and `is_file_request_vocabulary` ^0.8.0,
  which takes `Suit` from `is_trajectory_os_user_vocabulary`. A caller moves
  to both with this release.
- Requires `is_relative_path_vocabulary` ^0.2.2 and
  `is_conversation_vocabulary` ^0.13.1. With these, a path, a program name,
  its arguments and a post's text refuse text JSON may not carry when they
  are built, so of the inputs only a `RequestBody` holding such text still
  makes `Action.toJson` throw.
- What is written, and what `Action.read` accepts, is unchanged.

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
