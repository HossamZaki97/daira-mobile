import 'package:daira/app/router.dart';
import 'package:daira/core/config.dart';
import 'package:daira/core/models/account.dart';
import 'package:daira/core/models/activity.dart';
import 'package:daira/core/models/app_settings.dart';
import 'package:daira/core/models/circle.dart';
import 'package:daira/core/models/contacts.dart';
import 'package:daira/core/models/money.dart';
import 'package:daira/core/pro_store.dart';
import 'package:daira/core/providers.dart';
import 'package:daira/core/remote_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('deep links', () {
    test('invite link', () {
      final link = DeepLink.parse(Uri.parse('daira://join?invite=abcd-efgh-2345'));
      expect(link, isA<InviteLink>());
      expect((link! as InviteLink).code, 'ABCDEFGH2345');
    });

    test('https invitation link from the server', () {
      final url = inviteLink('ABCDEFGH2345');
      expect(url, 'https://daira.rs-sa.com/daira/join?invite=ABCDEFGH2345');
      expect((DeepLink.parse(Uri.parse(url))! as InviteLink).code, 'ABCDEFGH2345');
      expect(DeepLink.parse(Uri.parse('https://evil.example/daira/join?invite=ABCDEFGH2345')), isNull);
      expect(DeepLink.parse(Uri.parse('https://daira.rs-sa.com/other?invite=ABCDEFGH2345')), isNull);
    });

    test('account codes typed or scanned', () {
      expect(normalizeAccountCode(' da 7k3m9q '), 'DA-7K3M9Q');
      expect(normalizeAccountCode('DA-7K3M9Q'), 'DA-7K3M9Q');
      expect(normalizeAccountCode('hello'), isNull);
    });

    test('auth callback', () {
      expect(DeepLink.parse(Uri.parse('daira://auth-callback')), isA<AuthCallbackLink>());
    });

    test('rejects other schemes, hosts and extra parameters', () {
      expect(DeepLink.parse(Uri.parse('daira-odoo://join?invite=ABCDEFGH2345')), isNull);
      expect(DeepLink.parse(Uri.parse('daira://evil?invite=ABCDEFGH2345')), isNull);
      expect(DeepLink.parse(Uri.parse('daira://join?invite=ABCDEFGH2345&x=1')), isNull);
      expect(DeepLink.parse(Uri.parse('daira://join?invite=ABCDEFGH234O')), isNull); // O is not in the alphabet
    });

    test('normalizes pasted codes', () {
      expect(normalizeInviteCode(' abcd efgh 2345 '), 'ABCDEFGH2345');
      expect(normalizeInviteCode('abcd‐efgh–2345'), 'ABCDEFGH2345');
      expect(normalizeInviteCode('short'), isNull);
    });
  });

  group('endpoint', () {
    test('builds API URLs with query', () {
      const config = AppConfig('https://daira.example.com');
      expect(
        config.endpoint('/circles', {'status': 'active'}).toString(),
        'https://daira.example.com/daira/api/v1/circles?status=active',
      );
    });

    test('plain HTTP only for private hosts when allowed', () {
      expect(const AppConfig('http://10.0.2.2:8019', allowLocalHttp: true).endpoint('/home').port, 8019);
      expect(() => const AppConfig('http://example.com', allowLocalHttp: true).endpoint('/home'), throwsArgumentError);
      expect(() => const AppConfig('http://10.0.2.2:8019').endpoint('/home'), throwsArgumentError);
    });

    test('rejects odd paths', () {
      const config = AppConfig('https://daira.example.com');
      expect(() => config.endpoint('home'), throwsArgumentError);
      expect(() => config.endpoint('/a//b'), throwsArgumentError);
      expect(() => config.endpoint('/a?b'), throwsArgumentError);
    });
  });

  group('money', () {
    test('parses typed amounts exactly', () {
      expect(Money.parseMinor('1250', 2), 125000);
      expect(Money.parseMinor('1,250.5', 2), 125050);
      expect(Money.parseMinor('١٢٥٠٫٥', 2), 125050);
      expect(Money.parseMinor('10.125', 3), 10125);
      expect(Money.parseMinor('10.5', 0), isNull);
      expect(Money.parseMinor('0', 2), isNull);
      expect(Money.parseMinor('-5', 2), isNull);
      expect(Money.parseMinor('abc', 2), isNull);
    });

    test('decimal string for the server', () {
      expect(const Money(125050, currency: 'EGP', decimals: 2).toDecimalString(), '1250.50');
      expect(const Money(5, currency: 'KWD', decimals: 3).toDecimalString(), '0.005');
      expect(const Money(700, currency: 'JPY', decimals: 0).toDecimalString(), '700');
    });

    test('formats without needless decimals', () {
      expect(const Money(125000, currency: 'EGP', decimals: 2).amount('en'), '1,250');
      expect(const Money(125050, currency: 'EGP', decimals: 2).amount('en'), '1,250.50');
    });
  });

  group('models', () {
    test('circle detail', () {
      final circle = Circle.fromJson({
        'id': 'c1',
        'name': 'Family',
        'status': 'active',
        'version': 4,
        'currency': 'EGP',
        'decimals': 2,
        'installment_minor': 100000,
        'cadence': 'month',
        'interval': 1,
        'start_date': '2026-01-01',
        'organizer_id': 'p1',
        'actor_member_id': 'm2',
        'is_organizer': false,
        'current_round': 2,
        'members': [
          {'id': 'm1', 'name': 'Mona', 'shares': 1, 'organizer': true, 'linked': true},
          {'id': 'm2', 'name': 'Ali', 'shares': 2, 'linked': true},
        ],
        'rounds': [
          {
            'number': 2,
            'recipient_id': 'm2',
            'recipient': 'Ali',
            'due_date': '2026-02-01',
            'expected_minor': 300000,
            'approved_minor': 100000,
            'remaining_minor': 200000,
            'state': 'collecting',
            'overdue': true,
            'obligations': [
              {'id': 'o1', 'member_id': 'm2', 'member': 'Ali', 'amount_minor': 200000, 'state': 'reported', 'version': 3},
            ],
          },
        ],
      });
      expect(circle.me?.name, 'Ali');
      expect(circle.totalShares, 3);
      expect(circle.currentRound?.progress, closeTo(1 / 3, 1e-9));
      expect(circle.currentRound?.obligations.single.state, ObligationState.reported);
      expect(circle.currentRound?.obligations.single.version, 3);
      expect(circle.currentRound?.state, RoundState.collecting);
    });

    test('organizer data added in 1.1', () {
      final c = Circle.fromJson({
        'id': 'c', 'name': 'N', 'status': 'active', 'version': 3, 'currency': 'EGP', 'decimals': 2,
        'installment_minor': 1000, 'cadence': 'month', 'interval': 1, 'organizer_id': 'p', 'is_organizer': true,
        'actor_member_id': 'm1', 'current_round': 2, 'muted': true, 'can_undo_receipt': true,
        'random_order': true, 'already_started': true,
        'reminders': {'before': 3, 'on_due': true, 'overdue': false, 'sent': 1, 'limit': 3, 'available': false,
                      'next_at': '2026-11-20T10:00:00Z'},
        'members': [
          {'id': 'm1', 'name': 'A', 'shares': 1, 'received_rounds': [1], 'contact_id': 'k1', 'account_name': 'Aa'},
          {'id': 'm2', 'name': 'B', 'shares': 1},
        ],
        'rounds': [
          {'number': 1, 'recipient_id': 'm1', 'recipient': 'A', 'expected_minor': 2000, 'approved_minor': 2000,
           'remaining_minor': 0, 'state': 'completed', 'received_by': 'organizer', 'received_at': '2026-11-01T10:00:00Z',
           'obligations': [
             {'id': 'o1', 'member_id': 'm1', 'member': 'A', 'amount_minor': 1000, 'state': 'approved',
              'method': 'cash', 'note': 'n', 'recorded_by': 'organizer'},
             {'id': 'o2', 'member_id': 'm2', 'member': 'B', 'amount_minor': 1000, 'state': 'approved', 'method': 'gold'},
           ]},
          {'number': 2, 'recipient_id': 'm2', 'recipient': 'B', 'expected_minor': 2000, 'approved_minor': 0,
           'remaining_minor': 2000, 'state': 'collecting', 'obligations': []},
          {'number': 3, 'recipient_id': 'm1', 'recipient': 'A', 'expected_minor': 2000, 'approved_minor': 0,
           'remaining_minor': 2000, 'state': 'collecting', 'obligations': []},
        ],
      });
      expect(c.reminders!.before, 3);
      expect(c.reminders!.available, isFalse);
      expect(c.muted && c.canUndoReceipt, isTrue);
      expect(c.members.first.receivedRounds, [1]);
      expect(c.members.first.accountName, 'Aa');
      expect(c.lastClosedRound!.receivedBy, 'organizer');
      // The current round has not been handed over yet: it can still move.
      expect(c.futureRounds.map((r) => r.number), [2, 3]);
      expect(c.randomOrder && c.alreadyStarted, isTrue);
      final paid = c.rounds.first.obligations;
      expect(paid.first.method, PaymentMethod.cash);
      expect(paid.first.recordedByOrganizer, isTrue);
      expect(paid.last.method, isNull);
      expect(c.rounds.first.paidCount, 2);
    });

        test('home skips unknown action types', () {
      final home = HomeData.fromJson({
        'actions': [
          {'type': 'pay', 'circle_id': 'c', 'circle': 'C', 'round_number': 1, 'amount_minor': 5, 'currency': 'EGP', 'decimals': 2},
          {'type': 'future_type'},
        ],
        'upcoming': [],
        'next_turn': null,
        'active_circles': 1,
        'unread_notifications': 2,
      });
      expect(home.actions.single.type, HomeActionType.pay);
      expect(home.nextTurn, isNull);
      expect(home.unreadNotifications, 2);
    });

    test('settings defaults', () {
      final settings = AppSettings.fromJson({
        'update': {'required': false, 'available': true, 'latest_build': 9},
        'currencies': [
          {'code': 'EGP', 'decimals': 2, 'symbol': 'E£'},
        ],
        'default_currency': 'EGP',
      });
      expect(settings.signupEnabled, isTrue);
      expect(settings.features.invitations, isTrue);
      expect(settings.currency('EGP')?.decimals, 2);
      expect(settings.suggestedCurrency, 'EGP');
      final state = StartupState(StartupStatus.ready, settings: settings);
      expect(state.offerUpdate, isTrue);
      expect(StartupState(StartupStatus.ready, settings: settings, skippedBuild: 9).offerUpdate, isFalse);
    });
  });

  group('router gates', () {
    String? go(StartupStatus status, bool signedIn, String at) =>
        redirectFor(status: status, signedIn: signedIn, location: at);

    test('backend gates win over everything', () {
      expect(go(StartupStatus.loading, true, Routes.home), Routes.splash);
      expect(go(StartupStatus.maintenance, true, Routes.home), Routes.maintenance);
      expect(go(StartupStatus.updateRequired, false, Routes.signIn), Routes.update);
      expect(go(StartupStatus.offline, true, Routes.home), Routes.offline);
      expect(go(StartupStatus.unavailable, true, Routes.offline), isNull);
    });

    test('session decides between sign-in and the app', () {
      expect(go(StartupStatus.ready, false, Routes.home), Routes.welcome);
      expect(go(StartupStatus.ready, false, Routes.circle('c1')), Routes.welcome);
      expect(go(StartupStatus.ready, false, Routes.signIn), isNull);
      expect(go(StartupStatus.ready, false, Routes.verify), isNull);
      expect(go(StartupStatus.ready, true, Routes.welcome), Routes.home);
      expect(go(StartupStatus.ready, false, Routes.content('terms')), isNull);
      expect(go(StartupStatus.ready, true, Routes.content('terms')), isNull);
      expect(go(StartupStatus.ready, true, Routes.circle('c1')), isNull);
      expect(go(StartupStatus.ready, true, Routes.signIn), Routes.home);
      expect(go(StartupStatus.ready, true, Routes.splash), Routes.home);
      expect(go(StartupStatus.ready, true, Routes.home), isNull);
    });
  });

  group('Daira Pro', () {
    test('plan from /me: enabled, products, trial and limits survive the local copy', () {
      final plan = Plan.fromJson({
        'pro': false,
        'enabled': true,
        'products': ['daira_pro_monthly', 'daira_pro_yearly'],
        'trial_days': 7,
        'active_circles': 2,
        'free_active_circles': 2,
      });
      final copy = Plan.fromJson(plan.toJson());
      expect(copy.enabled, isTrue);
      expect(copy.products, ['daira_pro_monthly', 'daira_pro_yearly']);
      expect((copy.trialDays, copy.activeCircles, copy.freeActiveCircles), (7, 2, 2));
      expect(copy.fromStore, isFalse);
    });

    test('older servers send no enabled flag: no paywall', () {
      final plan = Plan.fromJson({'pro': true, 'platform': 'staff'});
      expect(plan.enabled, isFalse);
      expect(plan.products, isEmpty);
      expect(Plan.fromJson({'pro': true, 'platform': 'ios'}).fromStore, isTrue);
    });

    test('Google Play trial periods', () {
      expect(isoDays('P7D'), 7);
      expect(isoDays('P1W'), 7);
      expect(isoDays('P2W'), 14);
      expect(isoDays('P1M'), 30);
      expect(isoDays('nonsense'), 0);
    });
  });

  group('Remote Config (docs/REMOTE-CONFIG.md)', () {
    test('only a plain https address is accepted', () {
      expect(RemoteSettings.cleanUrl('https://api.example.com'), 'https://api.example.com');
      expect(RemoteSettings.cleanUrl(' https://api.example.com/ '), 'https://api.example.com');
      expect(RemoteSettings.cleanUrl('http://api.example.com'), isNull);
      expect(RemoteSettings.cleanUrl('https://api.example.com/odoo'), isNull);
      expect(RemoteSettings.cleanUrl('https://user@api.example.com'), isNull);
      expect(RemoteSettings.cleanUrl(''), isNull);
    });

    test('outage message in the app language, the other one when only one is written', () {
      const both = RemoteSettings(outageActive: true, outageMessageAr: 'عطل', outageMessageEn: 'Outage');
      expect((both.outageMessage('ar'), both.outageMessage('en')), ('عطل', 'Outage'));
      expect(const RemoteSettings(outageActive: true, outageMessageAr: 'عطل').outageMessage('en'), 'عطل');
      expect(const RemoteSettings(outageMessageAr: 'عطل').outageMessage('ar'), isNull);
    });

    test('without Firebase the last values on this phone are used', () async {
      SharedPreferences.setMockInitialValues({
        'remote_settings': '{"api_base_url":"https://new.example.com","outage_active":true,"outage_message_ar":"","outage_message_en":"Back soon"}',
      });
      final settings = await RemoteSettings.load(await SharedPreferences.getInstance(), firebase: false);
      expect(settings.apiBaseUrl, 'https://new.example.com');
      expect(settings.outageMessage('ar'), 'Back soon');
      SharedPreferences.setMockInitialValues({'remote_settings': 'not json'});
      expect((await RemoteSettings.load(await SharedPreferences.getInstance(), firebase: false)).apiBaseUrl, isNull);
    });

    test('a moved server keeps the stored sessions', () {
      const builtIn = AppConfig('https://daira.rs-sa.com');
      final moved = AppConfig('https://api.example.com', scopeOrigin: builtIn.scope);
      expect(moved.scope, builtIn.scope);
      expect(moved.endpoint('/me').host, 'api.example.com');
    });
  });
}
