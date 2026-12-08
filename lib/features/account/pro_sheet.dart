import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/account.dart';
import '../../core/pro_store.dart';
import '../../core/providers.dart';
import '../../design/design.dart';
import '../../l10n/messages.dart';

/// The account's plan when store subscriptions apply to it, otherwise null.
Plan? proOffered(WidgetRef ref) {
  final plan = ref.read(sessionProvider)?.profile.plan;
  return plan != null && plan.enabled ? plan : null;
}

/// «دايرة برو» paywall. Opens only while subscriptions apply to the account and it has no Pro yet.
/// Returns true when Pro started (bought or restored).
Future<bool> showProSheet(BuildContext context, WidgetRef ref, {bool limitReached = false}) async {
  final plan = proOffered(ref);
  if (plan == null || plan.pro) return false;
  final activated = await showAppSheet<bool>(context, builder: (_) => ProSheet(plan: plan, limitReached: limitReached));
  if (activated == true && context.mounted) showToast(context, context.l10n.proActivated, tone: Tone.success);
  return activated == true;
}

/// A circle could not start because of the free limit: offers Pro instead of an error.
/// The stored profile may predate the switch in Odoo (the limit came from the server just now),
/// so it is refreshed before deciding. Returns null when Pro is not offered to this account
/// (show the error as usual), otherwise whether Pro started, so the caller can try again.
Future<bool?> offerProForLimit(BuildContext context, WidgetRef ref, Object error) async {
  if (error is! ApiException || error.code != 'plan_limit') return null;
  if (proOffered(ref) == null) {
    try {
      await ref.read(accountRepositoryProvider).me();
    } catch (_) {
      return null;
    }
  }
  if (!context.mounted || proOffered(ref) == null) return null;
  return showProSheet(context, ref, limitReached: true);
}

/// Store page where the person cancels or changes the subscription.
Future<void> openManageSubscription(Plan plan) async {
  final Uri url;
  if (plan.platform == 'ios') {
    url = Uri.parse('https://apps.apple.com/account/subscriptions');
  } else {
    final package = (await PackageInfo.fromPlatform()).packageName;
    url = Uri.https('play.google.com', '/store/account/subscriptions', {
      if (plan.productId != null) 'sku': plan.productId!,
      'package': package,
    });
  }
  await launchUrl(url, mode: LaunchMode.externalApplication);
}

class ProSheet extends ConsumerStatefulWidget {
  const ProSheet({required this.plan, this.limitReached = false, super.key});
  final Plan plan;
  final bool limitReached;

  @override
  ConsumerState<ProSheet> createState() => _ProSheetState();
}

class _ProSheetState extends ConsumerState<ProSheet> {
  late final ProStore _store = ref.read(proStoreProvider);
  StreamSubscription<ProEvent>? _events;
  List<ProOffer>? _offers;
  Object? _loadError;
  String? _selected;
  bool _buying = false;
  bool _restoring = false;
  String? _message;
  Tone _messageTone = Tone.info;

  @override
  void initState() {
    super.initState();
    _store.start();
    _events = _store.events.listen(_onEvent);
    _load();
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _offers = null;
    });
    try {
      final offers = await _store.offers(widget.plan);
      if (!mounted) return;
      setState(() {
        _offers = offers;
        _selected = offers.isEmpty ? null : offers.first.id;
        if (offers.isEmpty) _loadError = const ApiException('store_unavailable');
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  void _onEvent(ProEvent event) {
    if (!mounted) return;
    final t = context.l10n;
    switch (event) {
      case ProActivated():
        Navigator.pop(context, true);
      case ProPending():
        setState(() {
          _buying = false;
          _message = t.proPending;
          _messageTone = Tone.pending;
        });
      case ProCancelled():
        setState(() => _buying = false);
      case ProNothingToRestore():
        setState(() {
          _restoring = false;
          _message = t.proNothingToRestore;
          _messageTone = Tone.info;
        });
      case ProFailed(:final error):
        setState(() {
          _buying = false;
          _restoring = false;
          _message = _errorText(t, error);
          _messageTone = Tone.danger;
        });
    }
  }

  String _errorText(AppLocalizations t, Object error) => switch (error) {
    ApiException(code: 'store_unavailable') => t.proStoreUnavailable,
    ApiException(code: 'verification_unavailable') => t.proCheckUnavailable,
    _ => t.error(error),
  };

  Future<void> _buy() async {
    final offer = _offers?.where((o) => o.id == _selected).firstOrNull;
    if (offer == null || _buying) return;
    setState(() {
      _buying = true;
      _message = null;
    });
    try {
      await _store.buy(offer);
    } catch (error) {
      _onEvent(ProFailed(error));
    }
  }

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() {
      _restoring = true;
      _message = null;
    });
    await _store.restore();
    if (mounted) setState(() => _restoring = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.colors;
    final muted = context.text.bodySmall?.copyWith(color: colors.textMuted);
    final offers = _offers;
    final selected = offers?.where((o) => o.id == _selected).firstOrNull;
    final store = ref.read(clientInfoProvider).platform == 'ios' ? 'App Store' : 'Google Play';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: colors.accentContainer, shape: BoxShape.circle),
              child: Icon(AppIcons.organizer, size: 24, color: colors.primary),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.proName, style: context.text.titleLarge),
                  Text(t.proTagline, style: context.text.bodyMedium?.copyWith(color: colors.textMuted)),
                ],
              ),
            ),
          ],
        ),
        if (widget.limitReached) ...[
          const SizedBox(height: Space.md),
          InlineBanner(title: t.proLimitReached(widget.plan.freeActiveCircles), tone: Tone.info),
        ],
        const SizedBox(height: Space.md),
        for (final benefit in [t.proBenefitUnlimited, t.proBenefitMembers, t.proBenefitFree])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xxs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.check, size: 20, color: colors.success),
                const SizedBox(width: Space.xs),
                Expanded(child: Text(benefit, style: context.text.bodyMedium)),
              ],
            ),
          ),
        const SizedBox(height: Space.lg),
        if (offers == null && _loadError == null)
          const Column(children: [Skeleton(height: 64), SizedBox(height: Space.xs), Skeleton(height: 64)])
        else if (_loadError != null)
          InlineBanner(
            title: _errorText(t, _loadError!),
            tone: Tone.pending,
            action: AppButton.text(label: t.retry, onPressed: _load),
          )
        else
          for (final offer in offers!) ...[
            _OfferTile(offer: offer, selected: offer.id == _selected, onTap: () => setState(() => _selected = offer.id)),
            const SizedBox(height: Space.xs),
          ],
        if (_message != null) ...[
          const SizedBox(height: Space.xs),
          InlineBanner(title: _message!, tone: _messageTone),
        ],
        const SizedBox(height: Space.md),
        AppButton(
          label: (selected?.trialDays ?? 0) > 0 ? t.proStartTrial : t.proSubscribe,
          loading: _buying,
          onPressed: selected == null || _restoring ? null : _buy,
        ),
        const SizedBox(height: Space.sm),
        // What the store will charge, said plainly before the purchase (App Store 3.1.2, Play policy).
        if (selected != null && selected.trialDays > 0) Text(t.proTrialNote(selected.trialDays, _priceLine(t, selected)), style: muted),
        Text(t.proRenewalNote(store), style: muted),
        const SizedBox(height: Space.xs),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _restoring
                ? const Padding(padding: EdgeInsets.all(Space.sm), child: RingLoader(size: 20))
                : AppButton.text(label: t.proRestore, onPressed: _buying ? null : _restore),
            AppButton.text(label: t.terms, onPressed: () => context.push(Routes.content('terms'))),
            AppButton.text(label: t.privacy, onPressed: () => context.push(Routes.content('privacy'))),
          ],
        ),
      ],
    );
  }
}

String _priceLine(AppLocalizations t, ProOffer offer) => offer.yearly ? t.proPerYear(offer.price) : t.proPerMonth(offer.price);

class _OfferTile extends StatelessWidget {
  const _OfferTile({required this.offer, required this.selected, required this.onTap});
  final ProOffer offer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.colors;
    final duration = context.reduceMotion ? Duration.zero : Motion.fast;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.lg),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: duration,
          padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer.withValues(alpha: 0.6) : colors.surface,
            borderRadius: BorderRadius.circular(Radii.lg),
            border: Border.all(color: selected ? colors.primary : colors.line, width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(
                selected ? AppIcons.checkboxOn : AppIcons.checkbox,
                size: 22,
                color: selected ? colors.primary : colors.textMuted,
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(offer.yearly ? t.proYearly : t.proMonthly, style: context.text.titleSmall),
                    Text(_priceLine(t, offer), style: context.text.bodyMedium),
                  ],
                ),
              ),
              if (offer.trialDays > 0) ...[
                const SizedBox(width: Space.xs),
                StatusChip(t.proTrialDays(offer.trialDays), tone: Tone.success),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
