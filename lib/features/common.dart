import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/models/circle.dart';
import '../design/design.dart';
import '../l10n/messages.dart';

/// Tone for each money state (see design-tokens.json status mapping).
Tone obligationTone(ObligationState state, {bool overdue = false}) => switch (state) {
  ObligationState.approved => Tone.success,
  ObligationState.reported => Tone.pending,
  ObligationState.pending => overdue ? Tone.danger : Tone.pending,
};

Tone roundTone(RoundState state) => switch (state) {
  RoundState.readyForPayout || RoundState.completed => Tone.success,
  _ => Tone.pending,
};

Tone circleTone(CircleStatus status) => switch (status) {
  CircleStatus.active => Tone.success,
  CircleStatus.suspended || CircleStatus.cancelled => Tone.danger,
  _ => Tone.info,
};

IconData obligationIcon(ObligationState state) => switch (state) {
  ObligationState.approved => AppIcons.confirmed,
  ObligationState.reported => AppIcons.waiting,
  ObligationState.pending => AppIcons.pay,
};

class ObligationChip extends StatelessWidget {
  const ObligationChip(this.state, {this.overdue = false, super.key});
  final ObligationState state;
  final bool overdue;

  @override
  Widget build(BuildContext context) => StatusChip(
    context.l10n.obligation(state, overdue: overdue),
    tone: obligationTone(state, overdue: overdue),
    icon: obligationIcon(state),
  );
}

/// The signed-in member's own installment, said from their side:
/// «لم تدفع بعد» · «بانتظار التأكيد» · «دفعت قسطك».
class MyPaymentChip extends StatelessWidget {
  const MyPaymentChip(this.state, {this.overdue = false, super.key});
  final ObligationState state;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return StatusChip(
      switch (state) {
        ObligationState.approved => t.myPaymentDone,
        ObligationState.reported => t.obligationReported,
        ObligationState.pending => overdue ? t.myPaymentLate : t.myPaymentDue,
      },
      tone: obligationTone(state, overdue: overdue),
      icon: obligationIcon(state),
    );
  }
}

/// «×2» next to a member with more than one share: noticed, not loud.
class SharesBadge extends StatelessWidget {
  const SharesBadge(this.shares, {super.key});
  final int shares;

  @override
  Widget build(BuildContext context) {
    if (shares <= 1) return const SizedBox.shrink();
    final colors = context.colors;
    return Semantics(
      label: context.l10n.sharesCount(shares),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsetsDirectional.only(start: Space.xs),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(Radii.pill)),
        child: Text(
          '×$shares',
          textDirection: TextDirection.ltr,
          style: context.text.labelSmall?.copyWith(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// A member's name with their shares badge, on one line.
class MemberName extends StatelessWidget {
  const MemberName(this.name, {this.shares = 1, this.style, super.key});
  final String name;
  final int shares;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? context.text.titleSmall)),
      SharesBadge(shares),
    ],
  );
}

class CircleStatusChip extends StatelessWidget {
  const CircleStatusChip(this.status, {super.key});
  final CircleStatus status;

  @override
  Widget build(BuildContext context) =>
      StatusChip(context.l10n.circleStatus(status), tone: circleTone(status));
}

/// "Every month", "Every 2 weeks"…
String cadenceLabel(AppLocalizations t, Cadence cadence, int interval) => switch (cadence) {
  Cadence.day => t.everyDays(interval),
  Cadence.week => t.everyWeeks(interval),
  Cadence.month => t.everyMonths(interval),
};

/// "just now", "5 min ago", "3 h ago", otherwise the date.
String relativeTime(AppLocalizations t, DateTime value, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).toUtc().difference(value.toUtc());
  if (diff.inMinutes < 1) return t.justNow;
  if (diff.inMinutes < 60) return t.minutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return t.hoursAgo(diff.inHours);
  return t.date(value);
}

/// Days until a calendar date (negative when past). Dates have no time zone.
int daysUntil(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final a = DateTime.utc(today.year, today.month, today.day);
  final b = DateTime.utc(date.year, date.month, date.day);
  return b.difference(a).inDays;
}

/// "Due today", "Due in 3 days", "3 days late".
String dueLabel(AppLocalizations t, DateTime date) {
  final days = daysUntil(date);
  if (days == 0) return t.dueToday;
  if (days > 0) return t.dueInDays(days);
  return t.daysLate(-days);
}

/// Shows an error from a command as a toast.
void showError(BuildContext context, Object error) => showToast(context, context.l10n.error(error), tone: Tone.danger);

/// Simple yes/no question. Returns true when confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  bool danger = false,
}) async {
  final t = context.l10n;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.cancel)),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: danger ? TextButton.styleFrom(foregroundColor: context.colors.danger) : null,
          child: Text(confirm),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Full-area failure with retry, used by every screen that loads data.
class LoadError extends StatelessWidget {
  const LoadError(this.error, {required this.onRetry, super.key});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final offline = error is ApiException && (error as ApiException).isOffline;
    return ErrorView(
      title: offline ? t.offlineTitle : t.unavailableTitle,
      message: t.error(error),
      retryLabel: t.retry,
      offline: offline,
      onRetry: onRetry,
    );
  }
}
