/// The actions an agent loop may propose: a sealed [Action] whose cases
/// each carry their own input and give back their own output, with the JSON
/// of each action and of its outcome.
///
/// No one program writes these. The agent loop proposes them, the flight
/// director decides them, and a driver carries an allowed one out.
library;

export 'src/action.dart';
export 'src/model_request_entry_id.dart';
