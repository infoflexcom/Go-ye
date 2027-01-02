import '../../data/session.dart';
import 'converts_repository.dart';

/// What the signed-in person may do to one decision, as the screens show it.
///
/// This decides which buttons appear. It is never the security boundary: the API
/// and the database refuse anything out of scope (403), and a refusal that reaches
/// the phone later is shown as a message. Mirrors `docs/PERMISSION_MATRIX.md`.
class ConvertPermissions {
  const ConvertPermissions({
    required this.canEditAll,
    required this.canEditStageAndNotes,
    required this.canReassign,
  });

  /// Every editable field: name, phone, address, language, stage, status, notes.
  final bool canEditAll;

  /// Only the stage and the notes. The follow-up worker's narrow rights.
  final bool canEditStageAndNotes;

  /// Move the decision to a receiving parish and/or a follow-up worker.
  final bool canReassign;

  bool get canEdit => canEditAll || canEditStageAndNotes;

  factory ConvertPermissions.of(SessionState session, ConvertRow convert) {
    final String? role = session.user?.role;
    final bool admin = session.isAdmin;
    // Leader roles are the ones with a governed unit level (country … parish).
    final bool leader = session.governedLevel != null;
    final String? myUnit = session.user?.orgUnitId;
    final bool ownUnit = myUnit != null && convert.ownerOrgUnitId == myUnit;
    final bool soulWinner = role == 'SOUL_WINNER';
    final bool followUpWorker = role == 'FOLLOWUP_WORKER';

    final bool all = admin || leader || (soulWinner && ownUnit);
    // A follow-up worker sees only stage and notes, whatever unit the decision is in.
    // Anyone else who is the assignee also gets the narrow rights.
    final String? me = session.user?.id;
    final bool assignee = me != null && convert.assignedFollowupUserId == me;
    final bool narrow = !all && (followUpWorker || assignee);

    return ConvertPermissions(
      canEditAll: all,
      canEditStageAndNotes: narrow,
      canReassign: admin || leader,
    );
  }
}
