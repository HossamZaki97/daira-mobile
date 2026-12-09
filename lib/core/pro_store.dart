import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'api/api_exception.dart';
import 'models/account.dart';
import 'providers.dart';

/// One «دايرة برو» plan as the store sells it on this phone.
class ProOffer {
  const ProOffer({required this.details, required this.yearly, required this.price, this.trialDays = 0});

  /// What the store needs to start the purchase (on Google Play: the offer, trial included).
  final ProductDetails details;
  final bool yearly;

  /// The renewing price in the store's local currency, e.g. «EGP 399.00».
  final String price;

  /// Free days before the first charge (0 = none).
  final int trialDays;

  String get id => details.id;
}

/// What happened to a purchase or a restore, for the paywall on screen.
sealed class ProEvent {
  const ProEvent();
}

/// Odoo confirmed the purchase with the store: the account has Pro now.
class ProActivated extends ProEvent {
  const ProActivated({this.restored = false});
  final bool restored;
}

/// The store is still waiting (for example carrier billing); Pro starts when it completes.
class ProPending extends ProEvent {
  const ProPending();
}

class ProCancelled extends ProEvent {
  const ProCancelled();
}

/// «Restore purchases» found nothing active for this store account.
class ProNothingToRestore extends ProEvent {
  const ProNothingToRestore();
}

class ProFailed extends ProEvent {
  const ProFailed(this.error);
  final Object error;
}

final proStoreProvider = Provider<ProStore>((ref) {
  final store = ProStore(ref);
  ref.onDispose(store.dispose);
  return store;
});

/// Store purchases for «دايرة برو». Every purchase is checked by Odoo with the store before Pro starts;
/// the app never decides it alone. The store is only touched while subscriptions apply to the account.
class ProStore {
  ProStore(this._ref);
  final Ref _ref;

  final _events = StreamController<ProEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _purchases;
  bool _restoring = false;
  bool _restoredSomething = false;

  Stream<ProEvent> get events => _events.stream;

  String get _platform => _ref.read(clientInfoProvider).platform;

  bool get _supported => _platform == 'android' || _platform == 'ios';

  /// Listens to the store from sign-in on, so a purchase that finishes later (pending payment,
  /// app closed during the purchase) still reaches Odoo.
  void start() {
    if (_purchases != null || !_supported) return;
    _purchases = InAppPurchase.instance.purchaseStream.listen(
      _onPurchases,
      onError: (Object error) => _events.add(ProFailed(error)),
    );
  }

  void dispose() {
    _purchases?.cancel();
    _events.close();
  }

  /// The plans for sale, yearly first. Empty when the store has none of [plan]'s products.
  Future<List<ProOffer>> offers(Plan plan) async {
    if (!_supported || plan.products.isEmpty) return const [];
    final store = InAppPurchase.instance;
    if (!await store.isAvailable()) throw const ApiException('store_unavailable');
    final response = await store.queryProductDetails(plan.products.toSet());
    if (response.error != null && response.productDetails.isEmpty) throw const ApiException('store_unavailable');
    final byId = <String, ProOffer>{};
    for (final details in response.productDetails) {
      final offer = _offer(details, plan);
      final current = byId[offer.id];
      // Google Play lists one entry per offer; keep the trial when the person may still use it.
      if (current == null || offer.trialDays > current.trialDays) byId[offer.id] = offer;
    }
    return byId.values.toList()..sort((a, b) => (b.yearly ? 1 : 0) - (a.yearly ? 1 : 0));
  }

  ProOffer _offer(ProductDetails details, Plan plan) {
    final yearly = details.id.contains('year');
    if (details is GooglePlayProductDetails && details.subscriptionIndex != null) {
      // Pricing phases: an optional free phase first, the renewing price last.
      final phases = details.productDetails.subscriptionOfferDetails![details.subscriptionIndex!].pricingPhases;
      final free = phases.where((p) => p.priceAmountMicros == 0).toList();
      return ProOffer(
        details: details,
        yearly: yearly,
        price: phases.last.formattedPrice,
        trialDays: free.isEmpty ? 0 : isoDays(free.first.billingPeriod),
      );
    }
    // The App Store gives the regular price; the trial (yearly plan only) is the one set in Odoo.
    return ProOffer(details: details, yearly: yearly, price: details.price, trialDays: yearly ? plan.trialDays : 0);
  }

  Future<void> buy(ProOffer offer) async {
    final started = await InAppPurchase.instance.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: offer.details),
    );
    if (!started) _events.add(const ProCancelled());
  }

  /// Sends every active purchase of this store account to Odoo again (new phone, reinstall).
  Future<void> restore() async {
    _restoring = true;
    _restoredSomething = false;
    try {
      await InAppPurchase.instance.restorePurchases();
      // Restored purchases arrive on the stream; give them a moment before saying there were none.
      await Future<void>.delayed(const Duration(seconds: 4));
      if (!_restoredSomething) _events.add(const ProNothingToRestore());
    } catch (error) {
      _events.add(ProFailed(error));
    } finally {
      _restoring = false;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _events.add(const ProPending());
        case PurchaseStatus.canceled:
          _events.add(const ProCancelled());
          await _complete(purchase);
        case PurchaseStatus.error:
          _events.add(ProFailed(purchase.error ?? const ApiException('purchase_invalid')));
          await _complete(purchase);
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          await _register(purchase);
      }
    }
  }

  Future<void> _register(PurchaseDetails purchase) async {
    final storeRef = _platform == 'ios' ? purchase.purchaseID : purchase.verificationData.serverVerificationData;
    if (storeRef == null || storeRef.isEmpty) return;
    try {
      await _ref
          .read(accountRepositoryProvider)
          .registerPurchase(platform: _platform, productId: purchase.productID, storeRef: storeRef);
      await _complete(purchase);
      if (_restoring) _restoredSomething = true;
      _events.add(ProActivated(restored: purchase.status == PurchaseStatus.restored));
    } on ApiException catch (error) {
      // Owned by another Daira account, or no longer valid: finished for this phone.
      // Anything else (offline, store check down) stays open so the store delivers it again.
      if (error.code == 'purchase_in_use' || error.code == 'purchase_invalid') await _complete(purchase);
      // An old expired subscription found by a restore is not news.
      if (!(error.code == 'purchase_invalid' && purchase.status == PurchaseStatus.restored)) {
        _events.add(ProFailed(error));
      }
    } catch (error) {
      _events.add(ProFailed(error));
    }
  }

  Future<void> _complete(PurchaseDetails purchase) async {
    if (!purchase.pendingCompletePurchase) return;
    try {
      await InAppPurchase.instance.completePurchase(purchase);
    } catch (error) {
      debugPrint('[pro] complete failed: $error');
    }
  }
}

/// Days in an ISO 8601 period from Google Play (P7D, P1W, P1M, P1Y).
int isoDays(String period) {
  final match = RegExp(r'^P(?:(\d+)Y)?(?:(\d+)M)?(?:(\d+)W)?(?:(\d+)D)?$').firstMatch(period);
  if (match == null) return 0;
  int part(int i) => int.tryParse(match.group(i) ?? '') ?? 0;
  return part(1) * 365 + part(2) * 30 + part(3) * 7 + part(4);
}
