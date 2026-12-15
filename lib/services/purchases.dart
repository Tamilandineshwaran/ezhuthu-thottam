import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'progress_store.dart';

/// Google Play product ids for the "Full garden" subscription. Create these
/// in Play Console (Monetize > Subscriptions) with the same ids.
const Set<String> fullGardenProductIds = {
  'full_garden_monthly',
  'full_garden_yearly',
};

enum StoreState { loading, ready, unavailable }

/// Whether the child's garden is fully unlocked.
abstract class Entitlement implements Listenable {
  bool get unlocked;
}

/// Google Play Billing. The unlock is cached on the phone so the app works
/// offline, and refreshed from Google Play whenever the store is reachable.
class PlayPurchases extends ChangeNotifier implements Entitlement {
  PlayPurchases(this._store, {InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance;

  final ProgressStore _store;
  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool _unlocked = false;
  StoreState state = StoreState.loading;
  List<ProductDetails> products = const [];
  bool busy = false;

  /// A short note for the grown-up area after buy or restore.
  String? note;

  @override
  bool get unlocked => _unlocked;

  Future<void> init() async {
    _unlocked = await _store.loadUnlocked();
    notifyListeners();
    _sub = _iap.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) {
        busy = false;
        note = 'Google Play could not finish that. Please try again.';
        notifyListeners();
      },
    );
    await refresh();
  }

  /// Loads prices and the current subscription status from Google Play.
  Future<void> refresh() async {
    try {
      if (!await _iap.isAvailable()) {
        state = StoreState.unavailable;
        notifyListeners();
        return;
      }
      final response = await _iap.queryProductDetails(fullGardenProductIds);
      products = [...response.productDetails]
        ..sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
      state = StoreState.ready;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final addition = _iap
            .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        final past = await addition.queryPastPurchases();
        if (past.error == null) {
          final active = past.pastPurchases.any(
            (p) =>
                fullGardenProductIds.contains(p.productID) &&
                p.status == PurchaseStatus.purchased,
          );
          await _setUnlocked(active);
          for (final p in past.pastPurchases) {
            if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          }
        }
      }
    } catch (e) {
      debugPrint('Store refresh failed: $e');
      state = StoreState.unavailable;
    }
    notifyListeners();
  }

  Future<void> buy(ProductDetails product) async {
    if (busy) return;
    busy = true;
    note = null;
    notifyListeners();
    try {
      await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (e) {
      busy = false;
      note = 'Google Play could not start the purchase. Please try again.';
      notifyListeners();
    }
  }

  Future<void> restore() async {
    busy = true;
    note = null;
    notifyListeners();
    try {
      await _iap.restorePurchases();
      await refresh();
      note = _unlocked
          ? 'Your subscription is active. Every letter is open.'
          : 'No active subscription was found for this Google account.';
    } catch (e) {
      note = 'Google Play could not be reached. Please try again online.';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (!fullGardenProductIds.contains(p.productID)) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _setUnlocked(true);
          note = 'Thank you. Every letter is now open.';
          busy = false;
        case PurchaseStatus.pending:
          note = 'Waiting for Google Play to confirm the payment.';
        case PurchaseStatus.error:
          note = 'The purchase did not go through.';
          busy = false;
        case PurchaseStatus.canceled:
          note = null;
          busy = false;
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    notifyListeners();
  }

  Future<void> _setUnlocked(bool v) async {
    if (_unlocked == v) return;
    _unlocked = v;
    await _store.saveUnlocked(v);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
