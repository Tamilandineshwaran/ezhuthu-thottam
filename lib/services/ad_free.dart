import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'progress_store.dart';

/// The Google Play product that turns ads off for good. Create a one-time
/// product with this id in Play Console (Monetize > Products > In-app
/// products).
const String adFreeProductId = 'no_ads';

enum StoreState { loading, ready, unavailable }

/// The one-time purchase that removes every ad.
abstract class AdFree implements Listenable {
  /// True once bought. Ads stay off from then on.
  bool get owned;
  StoreState get state;

  /// The price Google Play shows in the buyer's own currency, or null.
  String? get price;
  bool get busy;

  /// A short note for the grown-up area after a buy or restore.
  String? get note;

  Future<void> buy();
  Future<void> restore();
}

/// Not on sale. Used in tests and before Play is set up.
class AdFreeNotOnSale extends ChangeNotifier implements AdFree {
  @override
  bool get owned => false;
  @override
  StoreState get state => StoreState.unavailable;
  @override
  String? get price => null;
  @override
  bool get busy => false;
  @override
  String? get note => null;
  @override
  Future<void> buy() async {}
  @override
  Future<void> restore() async {}
}

/// Google Play Billing. The purchase is kept on the phone so ads stay off
/// offline, and checked again with Google Play whenever it can be reached.
class PlayAdFree extends ChangeNotifier implements AdFree {
  PlayAdFree(this._store, {InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance;

  final ProgressStore _store;
  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  ProductDetails? _product;

  bool _owned = false;
  @override
  StoreState state = StoreState.loading;
  @override
  bool busy = false;
  @override
  String? note;

  @override
  bool get owned => _owned;

  @override
  String? get price => _product?.price;

  Future<void> init() async {
    _owned = await _store.loadAdFree();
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

  /// Loads the price and checks Google Play for an earlier purchase.
  Future<void> refresh() async {
    try {
      if (!await _iap.isAvailable()) {
        state = StoreState.unavailable;
        notifyListeners();
        return;
      }
      final response = await _iap.queryProductDetails({adFreeProductId});
      _product = response.productDetails.isEmpty
          ? null
          : response.productDetails.first;
      state = _product == null ? StoreState.unavailable : StoreState.ready;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final addition = _iap
            .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        final past = await addition.queryPastPurchases();
        if (past.error == null) {
          final bought = past.pastPurchases.any(
            (p) =>
                p.productID == adFreeProductId &&
                p.status == PurchaseStatus.purchased,
          );
          // Google Play's list is the truth when it can be read, so a
          // refunded purchase brings ads back.
          await _setOwned(bought);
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

  @override
  Future<void> buy() async {
    final product = _product;
    if (busy || product == null) return;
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

  @override
  Future<void> restore() async {
    busy = true;
    note = null;
    notifyListeners();
    try {
      await _iap.restorePurchases();
      await refresh();
      note = _owned
          ? 'Ads are off on this phone. Thank you.'
          : 'No ad-free purchase was found for this Google account.';
    } catch (e) {
      note = 'Google Play could not be reached. Please try again online.';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.productID != adFreeProductId) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _setOwned(true);
          note = 'Thank you. Ads are now off.';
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

  Future<void> _setOwned(bool v) async {
    if (_owned == v) return;
    _owned = v;
    await _store.saveAdFree(v);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
