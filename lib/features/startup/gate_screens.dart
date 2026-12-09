import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/app_settings.dart';
import '../../core/providers.dart';
import '../../core/remote_settings.dart';
import '../../design/design.dart';
import '../../l10n/messages.dart';

/// First screen while /app/config loads: the mark with the orbiting segment.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    // Same size and colors as the Android launch screen (splash_mark), so the
    // static mark simply starts to turn.
    body: Center(child: RingLoader(size: 126, fadedRing: false, semanticLabel: context.l10n.loading)),
  );
}

/// Shown when the backend turned maintenance on.
class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final info = ref.watch(settingsProvider)?.maintenance;
    // From the server when it answers; from Remote Config when it cannot be reached (outage).
    final message = info != null && info.active ? info.message : null;
    final outage = ref.watch(remoteSettingsProvider).outageMessage(context.localeName);
    return _GateScaffold(
      child: MessageView(
        icon: AppIcons.maintenance,
        title: t.maintenanceTitle,
        body: message ?? outage ?? t.maintenanceBody,
        extra: info?.until == null ? null : StatusChip(t.maintenanceUntil(info!.until!), icon: AppIcons.clock),
        primary: _RetryButton(label: t.retry),
      ),
    );
  }
}

/// This build is blocked: the only way forward is the store. Calm, in Daira's look, with what is new;
/// when the person comes back from the store the app checks again by itself.
class UpdateRequiredScreen extends ConsumerStatefulWidget {
  const UpdateRequiredScreen({super.key});

  @override
  ConsumerState<UpdateRequiredScreen> createState() => _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends ConsumerState<UpdateRequiredScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.read(startupProvider.notifier).load(quiet: true));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final update = ref.watch(settingsProvider)?.update;
    final store = storeName(ref);
    return _GateScaffold(
      child: MessageView(
        showMark: true,
        title: t.updateRequiredTitle,
        body: t.updateRequiredBody,
        extra: _UpdateDetails(update),
        primary: AppButton(
          label: t.updateFromStore(store),
          icon: AppIcons.update,
          onPressed: update?.storeUrl == null ? null : () => openStore(update!.storeUrl!),
        ),
        secondary: update?.storeUrl == null ? _RetryButton(label: t.retry, text: true) : null,
      ),
    );
  }
}

/// No connection, or the server did not answer.
class OfflineScreen extends ConsumerWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final offline = ref.watch(startupProvider.select((s) => s.status)) == StartupStatus.offline;
    return _GateScaffold(
      child: MessageView(
        icon: offline ? AppIcons.offline : AppIcons.warning,
        title: offline ? t.offlineTitle : t.unavailableTitle,
        body: offline ? t.offlineBody : t.unavailableBody,
        // Developers only: which server the app tried, and the usual USB fix.
        extra: kDebugMode ? _DebugServer(ref.read(apiProvider).config.baseUrl) : null,
        primary: _RetryButton(label: t.retry),
      ),
    );
  }
}

bool _offeredThisRun = false;

/// Optional update: one calm sheet when the app opens, once per new build («Later» skips that build).
/// A build that becomes required on a date is offered at every start, with the date.
Future<void> offerUpdate(BuildContext context, WidgetRef ref) async {
  final startup = ref.read(startupProvider);
  final update = startup.settings?.update;
  if (_offeredThisRun || update == null || update.required || !update.available || update.storeUrl == null) return;
  final scheduled = update.requiredFrom != null;
  if (!scheduled && !startup.offerUpdate) return;
  _offeredThisRun = true;
  final later = await showAppSheet<bool>(context, builder: (_) => _UpdateSheet(update));
  if (later != false && !scheduled) await ref.read(startupProvider.notifier).skipUpdate();
}

String storeName(WidgetRef ref) => ref.read(clientInfoProvider).platform == 'ios' ? 'App Store' : 'Google Play';

class _UpdateSheet extends ConsumerWidget {
  const _UpdateSheet(this.update);
  final UpdateInfo update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: Space.xs),
        const DairaMark(size: 52),
        const SizedBox(height: Space.md),
        Text(t.updateSheetTitle, textAlign: TextAlign.center, style: context.text.titleLarge),
        const SizedBox(height: Space.xs),
        Text(t.updateSheetBody, textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(color: context.colors.textMuted)),
        const SizedBox(height: Space.md),
        _UpdateDetails(update),
        const SizedBox(height: Space.lg),
        AppButton(
          label: t.updateFromStore(storeName(ref)),
          icon: AppIcons.update,
          onPressed: () {
            Navigator.pop(context, false);
            openStore(update.storeUrl!);
          },
        ),
        const SizedBox(height: Space.xs),
        AppButton.text(label: t.updateLater, onPressed: () => Navigator.pop(context, true)),
      ],
    );
  }
}

/// Version, the date it becomes required (if any) and what is new.
class _UpdateDetails extends StatelessWidget {
  const _UpdateDetails(this.update);
  final UpdateInfo? update;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final info = update;
    if (info == null) return const SizedBox.shrink();
    final from = info.requiredFrom;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            if (info.latestVersion != null) StatusChip(t.updateVersion(info.latestVersion!), tone: Tone.info),
            if (from != null && !info.required)
              StatusChip(t.updateRequiredFrom(t.date(from)), tone: Tone.pending, icon: AppIcons.clock),
          ],
        ),
        if (info.notes != null) ...[const SizedBox(height: Space.md), _Notes(title: t.whatsNew, notes: info.notes!)],
      ],
    );
  }
}

/// Backend announcements (home banner). Dismissed ones stay hidden until restart.
class AnnouncementBanners extends ConsumerStatefulWidget {
  const AnnouncementBanners({super.key});

  @override
  ConsumerState<AnnouncementBanners> createState() => _AnnouncementBannersState();
}

class _AnnouncementBannersState extends ConsumerState<AnnouncementBanners> {
  final _dismissed = <int>{};

  @override
  Widget build(BuildContext context) {
    final items = (ref.watch(settingsProvider)?.announcements ?? const <Announcement>[])
        .where((a) => !_dismissed.contains(a.id))
        .toList();
    return Column(
      children: [
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.sm),
            child: InlineBanner(
              title: a.title,
              body: a.body,
              tone: a.warning ? Tone.danger : Tone.info,
              icon: a.warning ? AppIcons.warning : AppIcons.info,
              onDismiss: a.dismissible ? () => setState(() => _dismissed.add(a.id)) : null,
            ),
          ),
      ],
    );
  }
}

Future<void> openStore(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'market' || uri.scheme == 'itms-apps')) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class _GateScaffold extends StatelessWidget {
  const _GateScaffold({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: child));
}

class _RetryButton extends ConsumerWidget {
  const _RetryButton({required this.label, this.text = false});
  final String label;
  final bool text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void retry() => ref.read(startupProvider.notifier).load();
    return text
        ? AppButton.text(label: label, onPressed: retry, icon: AppIcons.refresh)
        : AppButton.secondary(label: label, onPressed: retry, icon: AppIcons.refresh);
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.title, required this.notes});
  final String title;
  final String notes;

  @override
  Widget build(BuildContext context) => AppCard(
    color: context.colors.surfaceSunken,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.labelLarge),
        const SizedBox(height: Space.xs),
        // One point per line, each with the check mark in Daira's accent.
        for (final line in notes.split('\n').map((l) => l.trim().replaceFirst(RegExp(r'^[-•*]\s*'), '')))
          if (line.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xxs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(AppIcons.check, size: 16, color: context.colors.accent),
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(child: Text(line, style: context.text.bodyMedium)),
                ],
              ),
            ),
      ],
    ),
  );
}

class _DebugServer extends StatelessWidget {
  const _DebugServer(this.url);
  final String url;

  @override
  Widget build(BuildContext context) {
    final port = Uri.tryParse(url)?.port ?? 8019;
    final local = url.contains('127.0.0.1') || url.contains('localhost');
    return AppCard(
      color: context.colors.surfaceSunken,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DEBUG · $url', style: context.text.labelMedium, textDirection: TextDirection.ltr),
          if (local) ...[
            const SizedBox(height: Space.xxs),
            SelectableText(
              'USB: adb reverse tcp:$port tcp:$port',
              style: context.text.bodySmall,
              textDirection: TextDirection.ltr,
            ),
          ],
        ],
      ),
    );
  }
}
