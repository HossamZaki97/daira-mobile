import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config.dart';
import '../core/pro_store.dart';
import '../core/providers.dart';
import '../core/push.dart';
import '../design/design.dart';
import '../features/startup/gate_screens.dart';
import '../features/state.dart';
import '../l10n/messages.dart';
import 'router.dart';

/// Signed-in frame: four tabs, the unread badge, links that opened the app,
/// and a refresh whenever the app comes back to the foreground.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.shell, super.key});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;
  late final PushController _push;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      refreshLists(ref.invalidate);
      ref.read(startupProvider.notifier).load(quiet: true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openLink(ref.read(pendingLinkProvider));
      if (mounted) offerUpdate(context, ref);
    });
    _push = PushController(
      ref,
      onOpenCircle: (id) {
        if (mounted) context.push(Routes.circle(id));
      },
      onOpenLinks: () {
        if (mounted) context.push(Routes.links);
      },
      onOpenContacts: () {
        if (mounted) context.push(Routes.contacts);
      },
      onForeground: (title, body, open) {
        refreshLists(ref.invalidate);
        if (mounted && title != null) showNotice(context, title: title, body: body, onOpen: open);
      },
    );
    _push.start();
    _startStore(ref.read(sessionProvider)?.profile.plan?.enabled == true);
  }

  /// «دايرة برو»: listen to the store while subscriptions apply to the account, so purchases that
  /// finish later (pending payment, app closed mid-purchase) still reach Odoo.
  void _startStore(bool enabled) {
    if (enabled) ref.read(proStoreProvider).start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _push.dispose();
    super.dispose();
  }

  void _openLink(DeepLink? link) {
    if (link == null || !mounted) return;
    ref.read(pendingLinkProvider.notifier).state = null;
    if (link is InviteLink) context.push(Routes.join(link.code));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pendingLinkProvider, (_, next) => _openLink(next));
    ref.listen(localeProvider, (_, _) => _push.languageChanged());
    // A new build announced while the app is open (config reloads on resume).
    ref.listen(startupProvider.select((s) => s.settings?.update.latestBuild), (_, _) => offerUpdate(context, ref));
    ref.listen(sessionProvider.select((s) => s?.profile.plan?.enabled == true), (_, enabled) => _startStore(enabled));
    final t = context.l10n;
    final unread = ref.watch(unreadProvider).valueOrNull ?? 0;
    final badge = unread > 99 ? '99+' : '$unread';
    final shell = widget.shell;
    Widget withBadge(IconData icon) =>
        Badge(isLabelVisible: unread > 0, label: Text(badge), child: Icon(icon));
    final tabs = [
      (AppIcons.home, AppIcons.homeActive, t.tabHome, false),
      (AppIcons.circles, AppIcons.circlesActive, t.tabCircles, false),
      (AppIcons.notifications, AppIcons.notificationsActive, t.tabNotifications, true),
      (AppIcons.account, AppIcons.accountActive, t.tabAccount, false),
    ];
    void select(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);
    // Tablets in landscape (iPad, large Android): the tabs move to a side rail, so the
    // content keeps its comfortable width without a stretched bar at the bottom.
    if (MediaQuery.sizeOf(context).width >= Sizes.railBreakpoint) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: select,
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.9,
                destinations: [
                  for (final (icon, active, label, badged) in tabs)
                    NavigationRailDestination(
                      icon: badged ? withBadge(icon) : Icon(icon),
                      selectedIcon: badged ? withBadge(active) : Icon(active),
                      label: Text(label),
                    ),
                ],
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.colors.line),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.line))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: select,
          destinations: [
            for (final (icon, active, label, badged) in tabs)
              NavigationDestination(
                icon: badged ? withBadge(icon) : Icon(icon),
                selectedIcon: badged ? withBadge(active) : Icon(active),
                label: label,
              ),
          ],
        ),
      ),
    );
  }
}
