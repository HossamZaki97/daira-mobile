import 'package:daira/core/api/client_info.dart';
import 'package:daira/core/models/account.dart';
import 'package:daira/core/models/app_settings.dart';
import 'package:daira/core/models/circle.dart';
import 'package:daira/core/models/money.dart';
import 'package:daira/design/design.dart';
import 'package:daira/features/circles/extras.dart';
import 'package:daira/features/create/currency_picker.dart';
import 'package:daira/l10n/messages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {Locale locale = const Locale('ar')}) => ProviderScope(
  child: MaterialApp(
    theme: DairaTheme.light,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    home: Scaffold(body: Center(child: child)),
  ),
);

Obligation _obligation({bool hasProof = false}) => Obligation.fromJson({
  'id': 'o1',
  'member_id': 'm1',
  'member': 'Sara',
  'amount_minor': 50000,
  'state': 'reported',
  'has_proof': hasProof,
}, (minor) => Money(minor, currency: 'EGP', decimals: 2));

void main() {
  testWidgets('payout details read left to right and copy the value', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    await tester.pumpWidget(_host(const PayoutDetails(title: 'ادفع لـMona', kind: 'instapay', value: 'mona@instapay')));
    final value = tester.widget<Text>(find.text('mona@instapay'));
    expect(value.textDirection, TextDirection.ltr);
    expect(find.textContaining('إنستاباي'), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(copied, 'mona@instapay');
  });

  test('every payout kind has a label in both languages', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final t = await AppLocalizations.delegate.load(locale);
      final labels = {for (final kind in payoutKinds) payoutKindLabel(t, kind)};
      expect(labels.length, payoutKinds.length);
    }
  });

  testWidgets('payer sees «attach» without a photo and «attached» with one', (tester) async {
    await tester.pumpWidget(_host(MyProof(circleId: 'c1', obligation: _obligation())));
    expect(find.text('أرفق صورة التحويل'), findsOneWidget);
    await tester.pumpWidget(_host(MyProof(circleId: 'c1', obligation: _obligation(hasProof: true))));
    expect(find.text('صورة التحويل مرفقة'), findsOneWidget);
    expect(find.text('عرض الصورة'), findsOneWidget);
  });

  test('a plan given by the team survives the saved session', () {
    final profile = Profile.fromJson({
      'id': 'p1',
      'name': 'Mona',
      'email': 'm@x.y',
      'plan': {'pro': true, 'expires_at': null, 'platform': 'staff', 'auto_renew': false},
    });
    expect(profile.isPro, isTrue);
    final again = Profile.fromJson(profile.toJson());
    expect((again.isPro, again.plan?.platform, again.plan?.expiresAt), (true, 'staff', null));
    expect(Profile.fromJson({'id': 'p2', 'name': 'Sara', 'email': 's@x.y'}).isPro, isFalse);
  });

  test('phone names for the connected-devices list are readable and ASCII', () {
    expect(ClientInfo.iosDeviceName('Version 18.1 (Build 22B83)'), 'iPhone | iOS 18.1');
    expect(ClientInfo.iosDeviceName('Version 17.6', tablet: true), 'iPad | iOS 17.6');
    expect(ClientInfo.iosDeviceName('unknown'), 'iPhone');
    expect(ClientInfo.asciiOnly('Xiaomi  Redmi · Note'), 'Xiaomi  Redmi  Note');
  });

  testWidgets('currency picker: suggested first, every currency reachable, search in Arabic', (tester) async {
    final currencies = [
      const Currency(code: 'EGP', decimals: 2, name: 'جنيه مصري', popular: true),
      const Currency(code: 'SAR', decimals: 2, name: 'ريال سعودي', popular: true),
      for (var i = 0; i < 40; i++) Currency(code: 'X${i.toString().padLeft(2, '0')}', decimals: 2, name: 'عملة $i'),
      const Currency(code: 'PKR', decimals: 2, name: 'روبية باكستاني'),
    ];
    await tester.pumpWidget(_host(CurrencyPicker(currencies: currencies, selected: 'EGP', suggested: const ['PKR'])));
    expect(find.text('مقترحة'), findsOneWidget);
    expect(find.text('روبية باكستاني'), findsOneWidget); // the country's currency is suggested
    await tester.enterText(find.byType(TextField), 'ريال');
    await tester.pump();
    expect(find.text('ريال سعودي'), findsOneWidget);
    expect(find.text('جنيه مصري'), findsNothing);
    await tester.enterText(find.byType(TextField), '39');
    await tester.pump();
    expect(find.text('عملة 39'), findsOneWidget); // the last of a long list is there
  });
}
