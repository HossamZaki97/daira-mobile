import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/account.dart';
import '../../core/providers.dart';
import '../../core/push.dart';
import '../../core/review_prompt.dart';
import '../../design/design.dart';
import '../../l10n/messages.dart';
import '../common.dart';
import '../contacts/link_sheets.dart';
import '../state.dart';
import '../settings/preference_controls.dart';
import '../startup/gate_screens.dart' show openStore;
import 'pro_sheet.dart';

/// Profile, preferences, security, help, sign out.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final profile = ref.watch(sessionProvider)?.profile;
    final content = ref.watch(settingsProvider)?.content ?? const <String>[];
    final info = ref.watch(clientInfoProvider);
    final pending = ref.watch(linksProvider).valueOrNull?.incoming.length ?? 0;
    Widget group(List<Widget> rows) => AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(indent: 56), row],
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.tabAccount)),
      body: PageBody(
        children: [
          AppCard(
            // Only the pencil edits the name, so a tap on the card never opens the keyboard.
            child: Row(
              children: [
                InitialsAvatar(profile?.name ?? '', size: 52, highlight: true),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile?.name ?? '', style: context.text.titleMedium),
                      if ((profile?.phone ?? profile?.email ?? '').isNotEmpty)
                        Text(
                          profile?.phone ?? profile?.email ?? '',
                          style: context.text.bodySmall,
                          textDirection: TextDirection.ltr,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: t.editName,
                  icon: Icon(AppIcons.edit, size: 20, color: context.colors.primary),
                  onPressed: () => showAppSheet<void>(context, builder: (_) => const _NameSheet()),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
          if (profile?.plan case final plan? when plan.pro || plan.enabled) ...[_ProCard(plan), const SizedBox(height: Space.sm)],
          if (profile?.isReview == true) InlineBanner(title: t.phoneReviewNotice, tone: Tone.info),
          const AccountIdCard(),
          SectionHeader(t.circlesAndLinks),
          group([
            NavRow(icon: AppIcons.contacts, title: t.contacts, onTap: () => context.push(Routes.contacts)),
            NavRow(
              icon: AppIcons.link,
              title: t.linkRequests,
              value: pending > 0 ? '$pending' : null,
              onTap: () => context.push(Routes.links),
            ),
            const _AutoJoinRow(),
          ]),
          // Language and appearance: one line each, chosen in a sheet.
          SectionHeader(t.preferences),
          group([
            NavRow(
              icon: AppIcons.language,
              title: t.language,
              value: ref.watch(localeProvider).languageCode == 'ar' ? t.arabic : t.english,
              onTap: () => showAppSheet<void>(
                context,
                builder: (context) => _ChoiceSheet(title: context.l10n.language, child: const LanguageSelector()),
              ),
            ),
            NavRow(
              icon: AppIcons.darkMode,
              title: t.appearance,
              value: switch (ref.watch(themeModeProvider)) {
                ThemeMode.light => t.themeLight,
                ThemeMode.dark => t.themeDark,
                ThemeMode.system => t.themeSystem,
              },
              onTap: () => showAppSheet<void>(
                context,
                builder: (context) => _ChoiceSheet(title: context.l10n.appearance, child: const ThemeSelector()),
              ),
            ),
          ]),
          if (profile?.isReview != true) ...[
            SectionHeader(t.security),
            group([
              if (ref.watch(settingsProvider)?.phoneAuthEnabled == true || profile?.phone != null)
                _phoneRow(context, ref, profile),
              NavRow(icon: AppIcons.password, title: t.changePassword, onTap: () => context.push(Routes.password)),
              NavRow(icon: AppIcons.devices, title: t.signedInDevices, onTap: () => context.push(Routes.sessions)),
            ]),
          ],
          SectionHeader(t.helpAndAbout),
          group([
            if (ref.watch(settingsProvider)?.update case final update?
                when update.available && !update.required && update.storeUrl != null)
              NavRow(
                icon: AppIcons.update,
                title: t.updateAvailableTitle,
                value: update.latestVersion,
                onTap: () => openStore(update.storeUrl!),
              ),
            if (content.contains('faq'))
              NavRow(icon: AppIcons.help, title: t.faq, onTap: () => context.push(Routes.content('faq'))),
            if (content.contains('help'))
              NavRow(icon: AppIcons.info, title: t.help, onTap: () => context.push(Routes.content('help'))),
            NavRow(icon: AppIcons.document, title: t.terms, onTap: () => context.push(Routes.content('terms'))),
            NavRow(icon: AppIcons.privacy, title: t.privacy, onTap: () => context.push(Routes.content('privacy'))),
            if (ref.watch(settingsProvider)?.update.storeUrl case final storeUrl?)
              NavRow(icon: AppIcons.rate, title: t.rateDaira, onTap: () => ReviewPrompt.openStorePage(storeUrl)),
          ]),
          const SizedBox(height: Space.xl),
          group([
            NavRow(
              icon: AppIcons.signOut,
              title: t.signOut,
              danger: true,
              onTap: () async {
                final ok = await confirmDialog(context, title: t.signOutTitle, body: t.signOutBody, confirm: t.signOut);
                if (ok) await ref.read(authRepositoryProvider).logout();
              },
            ),
          ]),
          const SizedBox(height: Space.lg),
          Center(child: Text(t.versionLabel(info.versionHeader), style: context.text.bodySmall)),
          // Out of the way, so it is never tapped instead of «sign out». Shown to every account,
          // the review account included (App Store 5.1.1(v): deletion must be reachable in the app).
          const SizedBox(height: Space.xl),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: context.colors.danger),
              onPressed: () => showAppSheet<void>(context, builder: (_) => const _DeleteSheet()),
              child: Text(t.deleteAccount),
            ),
          ),
          if (kDebugMode)
            ValueListenableBuilder<String>(
              valueListenable: pushStatus,
              builder: (context, value, _) => Center(
                child: Text('DEBUG push: $value', style: context.text.bodySmall, textDirection: TextDirection.ltr),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChoiceSheet extends StatelessWidget {
  const _ChoiceSheet({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: context.text.titleLarge),
      const SizedBox(height: Space.lg),
      child,
      const SizedBox(height: Space.lg),
      AppButton.text(label: context.l10n.close, onPressed: () => Navigator.pop(context)),
    ],
  );
}

/// «إضافتي مباشرة»: organizers I am linked with add me to new circles at once.
class _AutoJoinRow extends ConsumerStatefulWidget {
  const _AutoJoinRow();

  @override
  ConsumerState<_AutoJoinRow> createState() => _AutoJoinRowState();
}

class _AutoJoinRowState extends ConsumerState<_AutoJoinRow> {
  bool? _pending;

  Future<void> _set(bool value) async {
    setState(() => _pending = value);
    try {
      await ref.read(accountRepositoryProvider).update(autoJoin: value);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final value = _pending ?? ref.watch(sessionProvider)?.profile.autoJoin ?? true;
    return SwitchListTile(
      secondary: Icon(AppIcons.invite, color: context.colors.textMuted),
      title: Text(t.autoJoin, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: Text(t.autoJoinHint, style: context.text.bodySmall),
      value: value,
      onChanged: _pending == null ? _set : null,
    );
  }
}

class _NameSheet extends ConsumerStatefulWidget {
  const _NameSheet();

  @override
  ConsumerState<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends ConsumerState<_NameSheet> {
  late final _name = TextEditingController(text: ref.read(sessionProvider)?.profile.name);
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).update(name: _name.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.editName, style: context.text.titleLarge),
          const SizedBox(height: Space.xs),
          Text(t.editNameBody, style: context.text.bodySmall),
          const SizedBox(height: Space.lg),
          AppTextField(
            controller: _name,
            label: t.fullName,
            icon: AppIcons.user,
            maxLength: 100,
            autofocus: true,
            validator: (v) => (v ?? '').trim().isEmpty ? t.requiredField : null,
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: Space.lg),
          AppButton(label: t.save, loading: _busy, onPressed: _save),
        ],
      ),
    );
  }
}

/// Deleting needs the password; the server refuses while the person is in an active circle.
class _DeleteSheet extends ConsumerStatefulWidget {
  const _DeleteSheet();

  @override
  ConsumerState<_DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends ConsumerState<_DeleteSheet> {
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  Object? _error;

  /// Set when the server said the person is in an active circle; the next tap deletes anyway.
  ApiException? _active;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    // Taken now: signing out replaces this screen (and dismisses this sheet) before the confirmation is shown.
    final messenger = ScaffoldMessenger.maybeOf(context);
    final done = context.l10n.accountDeleted;
    try {
      await ref.read(accountRepositoryProvider).deleteAccount(_password.text, confirmActive: _active != null);
      // Signing out replaces this screen and dismisses this sheet; only the confirmation is left to show.
      if (messenger != null && messenger.mounted) {
        showToastOn(messenger, done, tone: Tone.success);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        // In an active circle: show what happens, the next tap deletes anyway.
        error.code == 'active_membership' ? _active = error : _error = error;
        _busy = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final error = _error;
    final message = error is ApiException && error.code == 'invalid_credentials'
        ? t.wrongPassword
        : error == null
        ? null
        : t.error(error);
    final active = _active;
    final circles = (active?.details['circles'] as List?)?.whereType<String>().join('، ') ?? '';
    final warning = active == null
        ? null
        : active.details['role'] == 'organizer'
        ? t.deleteActiveOrganizer(circles)
        : t.deleteActiveMember(circles);
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.deleteAccount, style: context.text.titleLarge),
          const SizedBox(height: Space.xs),
          Text(t.deleteBody, style: context.text.bodyMedium?.copyWith(color: context.colors.textMuted)),
          const SizedBox(height: Space.lg),
          if (warning != null) ...[InlineBanner(title: warning, tone: Tone.pending), const SizedBox(height: Space.md)],
          if (message != null) ...[InlineBanner(title: message, tone: Tone.danger), const SizedBox(height: Space.md)],
          AppTextField(
            controller: _password,
            label: t.password,
            icon: AppIcons.password,
            password: true,
            showPasswordLabel: t.showPassword,
            hidePasswordLabel: t.hidePassword,
            validator: (v) => (v ?? '').isEmpty ? t.requiredField : null,
          ),
          const SizedBox(height: Space.lg),
          AppButton(
            kind: ButtonKind.danger,
            label: active == null ? t.deleteForever : t.deleteConfirmActive,
            loading: _busy,
            onPressed: _delete,
          ),
          const SizedBox(height: Space.xs),
          AppButton.text(label: t.cancel, onPressed: _busy ? null : () => Navigator.pop(context)),
        ],
      ),
    );
  }
}

/// The sign-in number: add it, confirm it (once WhatsApp works) or change it.
Widget _phoneRow(BuildContext context, WidgetRef ref, Profile? profile) {
  final t = context.l10n;
  final canConfirm = ref.watch(settingsProvider)?.phoneVerificationAvailable == true;
  final verified = profile?.phoneVerified == true;
  final value = profile?.phone == null
      ? t.phoneLinkAction
      : verified
      ? t.phoneVerifiedLabel
      : canConfirm
      ? t.phoneConfirmAction
      : t.phoneNotConfirmed;
  return NavRow(
    icon: AppIcons.devices,
    title: t.phoneNumber,
    value: value,
    // A confirmed number changes only through WhatsApp.
    onTap: verified && !canConfirm ? null : () => context.push(verified ? Routes.changePhone : Routes.attachPhone),
  );
}

/// «دايرة برو»: on (where it comes from, until when, manage in the store), or offered when
/// subscriptions apply to the account (one quiet card that opens the paywall).
class _ProCard extends ConsumerWidget {
  const _ProCard(this.plan);
  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final colors = context.colors;
    final end = plan.expiresAt;
    final status = switch (plan.platform) {
      _ when !plan.pro => t.proTagline,
      'staff' => end == null ? t.proGivenNoEnd : t.proGivenUntil(t.date(end)),
      _ when end == null => t.proActive,
      _ => plan.autoRenew ? t.proRenews(t.date(end)) : t.proEnds(t.date(end)),
    };
    return AppCard(
      onTap: plan.pro ? null : () => showProSheet(context, ref),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: colors.accentContainer, shape: BoxShape.circle),
            child: Icon(AppIcons.organizer, size: 22, color: colors.primary),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.proName, style: context.text.titleSmall),
                Text(status, style: context.text.bodySmall),
              ],
            ),
          ),
          if (plan.pro && plan.fromStore)
            AppButton.text(label: t.proManage, onPressed: () => openManageSubscription(plan))
          else if (!plan.pro)
            DirectionalIcon(AppIcons.forward, size: 18, color: colors.textDisabled),
        ],
      ),
    );
  }
}
