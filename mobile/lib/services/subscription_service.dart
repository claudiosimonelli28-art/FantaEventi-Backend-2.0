import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'api_service.dart';

class FantaSpicciPackSpec {
  final String productId;
  final int fantaSpicci;
  final String fallbackPrice;
  final String badgeLabel;
  final String emoji;
  final String assetPath;

  const FantaSpicciPackSpec({
    required this.productId,
    required this.fantaSpicci,
    required this.fallbackPrice,
    required this.badgeLabel,
    required this.emoji,
    required this.assetPath,
  });
}

class SubscriptionService extends ChangeNotifier {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  static const String kNoAdsMonthlyProductId = 'no_ads_monthly';

  static const List<FantaSpicciPackSpec> fantaSpicciPacks = [
    FantaSpicciPackSpec(
      productId: 'fs_pack_200',
      fantaSpicci: 200,
      fallbackPrice: '0,99 €',
      badgeLabel: 'STARTER',
      emoji: '🪙',
      assetPath: 'assets/fantaspicci/pack_1_monete.png',
    ),
    FantaSpicciPackSpec(
      productId: 'fs_pack_1500',
      fantaSpicci: 1500,
      fallbackPrice: '4,99 €',
      badgeLabel: '+50% CONVENIENZA',
      emoji: '💰',
      assetPath: 'assets/fantaspicci/pack_2_portafoglio.png',
    ),
    FantaSpicciPackSpec(
      productId: 'fs_pack_3000',
      fantaSpicci: 3000,
      fallbackPrice: '8,99 €',
      badgeLabel: '🔥 PIÙ SCELTO',
      emoji: '💎',
      assetPath: 'assets/fantaspicci/pack_3_sacco.png',
    ),
    FantaSpicciPackSpec(
      productId: 'fs_pack_7000',
      fantaSpicci: 7000,
      fallbackPrice: '19,99 €',
      badgeLabel: 'SUPER SCORTA',
      emoji: '🏆',
      assetPath: 'assets/fantaspicci/pack_4_valigia.png',
    ),
    FantaSpicciPackSpec(
      productId: 'fs_pack_20000',
      fantaSpicci: 20000,
      fallbackPrice: '49,99 €',
      badgeLabel: '👑 BAULE LEGGENDARIO',
      emoji: '👑',
      assetPath: 'assets/fantaspicci/pack_5_baule.png',
    ),
  ];

  static final Map<String, FantaSpicciPackSpec> fantaSpicciPacksById = {
    for (final p in fantaSpicciPacks) p.productId: p,
  };

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  ProductDetails? _noAdsProduct;
  final Map<String, ProductDetails> _consumableProducts = {};
  bool _storeAvailable = false;
  bool _isProcessing = false;
  String? _activePurchasingProductId;
  String? _lastStatusMessage;
  bool _lastStatusIsError = false;

  ProductDetails? get noAdsProduct => _noAdsProduct;
  bool get storeAvailable => _storeAvailable;
  bool get isProcessing => _isProcessing;
  String? get activePurchasingProductId => _activePurchasingProductId;
  String? get lastStatusMessage => _lastStatusMessage;
  bool get lastStatusIsError => _lastStatusIsError;

  String get displayPrice => _noAdsProduct?.price ?? '2,49 €';

  String displayPriceForPack(FantaSpicciPackSpec pack) =>
      _consumableProducts[pack.productId]?.price ?? pack.fallbackPrice;

  Future<void> initialize() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    if (_purchaseSubscription != null) return;

    try {
      _storeAvailable = await InAppPurchase.instance.isAvailable();
      if (!_storeAvailable) return;

      _purchaseSubscription = InAppPurchase.instance.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object err) {
          _isProcessing = false;
          _activePurchasingProductId = null;
          _lastStatusIsError = true;
          _lastStatusMessage = 'Errore comunicazione Store: $err';
          notifyListeners();
        },
      );

      await refreshProducts();
    } catch (e) {
      debugPrint('SubscriptionService initialize notice: $e');
    }
  }

  Future<void> refreshProducts() async {
    if (!_storeAvailable) return;
    try {
      final allIds = <String>{
        kNoAdsMonthlyProductId,
        ...fantaSpicciPacksById.keys,
      };
      final response = await InAppPurchase.instance.queryProductDetails(allIds);
      for (final prod in response.productDetails) {
        if (prod.id == kNoAdsMonthlyProductId) {
          _noAdsProduct = prod;
        } else if (fantaSpicciPacksById.containsKey(prod.id)) {
          _consumableProducts[prod.id] = prod;
        }
      }
      if (response.productDetails.isNotEmpty) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('SubscriptionService refreshProducts notice: $e');
    }
  }

  void clearStatusMessage() {
    _lastStatusMessage = null;
    _lastStatusIsError = false;
  }

  Future<bool> buyNoAdsMonthly() async {
    clearStatusMessage();
    if (!_storeAvailable) {
      _lastStatusIsError = true;
      _lastStatusMessage =
          'Lo Store pagamenti (Google Play / App Store) non è raggiungibile su questo dispositivo.';
      notifyListeners();
      return false;
    }

    if (_noAdsProduct == null) {
      await refreshProducts();
    }

    if (_noAdsProduct == null) {
      _lastStatusIsError = true;
      _lastStatusMessage =
          'L\'abbonamento VIP No-Ads (2,49 €/mese) si attiverà automaticamente non appena FantaEventi sarà pubblicata sullo Store ufficiale!';
      notifyListeners();
      return false;
    }

    _isProcessing = true;
    _activePurchasingProductId = kNoAdsMonthlyProductId;
    notifyListeners();

    try {
      final param = PurchaseParam(productDetails: _noAdsProduct!);
      final started = await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
      if (!started) {
        _isProcessing = false;
        _activePurchasingProductId = null;
        notifyListeners();
      }
      return started;
    } catch (e) {
      _isProcessing = false;
      _activePurchasingProductId = null;
      _lastStatusIsError = true;
      _lastStatusMessage = 'Impossibile avviare il pagamento: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> buyFantaSpicciPack(FantaSpicciPackSpec pack) async {
    clearStatusMessage();
    if (!_storeAvailable) {
      _lastStatusIsError = true;
      _lastStatusMessage =
          'Lo Store pagamenti (Google Play / App Store) non è raggiungibile su questo dispositivo.';
      notifyListeners();
      return false;
    }

    if (!_consumableProducts.containsKey(pack.productId)) {
      await refreshProducts();
    }

    final product = _consumableProducts[pack.productId];
    if (product == null) {
      _lastStatusIsError = true;
      _lastStatusMessage =
          'Il pacchetto da ${pack.fantaSpicci} FantaSpicci (${pack.fallbackPrice}) sarà acquistabile non appena il codice "${pack.productId}" sarà attivo su App Store / Google Play!';
      notifyListeners();
      return false;
    }

    _isProcessing = true;
    _activePurchasingProductId = pack.productId;
    notifyListeners();

    try {
      final param = PurchaseParam(productDetails: product);
      final started = await InAppPurchase.instance.buyConsumable(
        purchaseParam: param,
        autoConsume: true,
      );
      if (!started) {
        _isProcessing = false;
        _activePurchasingProductId = null;
        notifyListeners();
      }
      return started;
    } catch (e) {
      _isProcessing = false;
      _activePurchasingProductId = null;
      _lastStatusIsError = true;
      _lastStatusMessage = 'Impossibile avviare l\'acquisto: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> restorePurchases() async {
    clearStatusMessage();
    if (!_storeAvailable) {
      _lastStatusIsError = true;
      _lastStatusMessage = 'Store non disponibile su questo dispositivo.';
      notifyListeners();
      return;
    }

    _isProcessing = true;
    notifyListeners();

    try {
      await InAppPurchase.instance.restorePurchases();
      await Future.delayed(const Duration(seconds: 2));
      if (_isProcessing) {
        _isProcessing = false;
        _activePurchasingProductId = null;
        if (ApiService().currentUser?.isNoAds == true) {
          _lastStatusIsError = false;
          _lastStatusMessage = 'Abbonamento VIP No-Ads ripristinato con successo!';
        } else {
          _lastStatusIsError = false;
          _lastStatusMessage = 'Nessun abbonamento attivo trovato sul tuo account Store.';
        }
        notifyListeners();
      }
    } catch (e) {
      _isProcessing = false;
      _activePurchasingProductId = null;
      _lastStatusIsError = true;
      _lastStatusMessage = 'Errore durante il ripristino acquisti.';
      notifyListeners();
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        _isProcessing = true;
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.canceled) {
        _isProcessing = false;
        _activePurchasingProductId = null;
        _lastStatusIsError = false;
        _lastStatusMessage = 'Operazione annullata.';
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.error) {
        _isProcessing = false;
        _activePurchasingProductId = null;
        _lastStatusIsError = true;
        _lastStatusMessage = purchase.error?.message ?? 'Pagamento non completato.';
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        if (purchase.pendingCompletePurchase) {
          try {
            await InAppPurchase.instance.completePurchase(purchase);
          } catch (_) {}
        }

        final platformName = Platform.isIOS ? 'ios' : 'android';
        final packSpec = fantaSpicciPacksById[purchase.productID];

        if (packSpec != null) {
          try {
            await ApiService().acquistaPacchettoFantaSpicci(
              productId: purchase.productID,
              platform: platformName,
              purchaseId: purchase.purchaseID ?? '',
            );
            _isProcessing = false;
            _activePurchasingProductId = null;
            _lastStatusIsError = false;
            _lastStatusMessage =
                '🪙 +${packSpec.fantaSpicci} FantaSpicci accreditati con successo nel tuo portafoglio!';
            notifyListeners();
          } catch (e) {
            _isProcessing = false;
            _activePurchasingProductId = null;
            _lastStatusIsError = true;
            _lastStatusMessage =
                'Pagamento ricevuto, ma errore sincronizzazione server: ${e.toString().replaceAll("Exception: ", "")}';
            notifyListeners();
          }
        } else {
          await ApiService().aggiornaAbbonamentoNoAds(
            attivo: true,
            productId: purchase.productID,
            platform: platformName,
            purchaseId: purchase.purchaseID ?? '',
          );

          _isProcessing = false;
          _activePurchasingProductId = null;
          _lastStatusIsError = false;
          _lastStatusMessage = '👑 Benvenuto in FantaEventi VIP! Tutte le pubblicità sono state rimosse.';
          notifyListeners();
        }
      }
    }
  }
}
