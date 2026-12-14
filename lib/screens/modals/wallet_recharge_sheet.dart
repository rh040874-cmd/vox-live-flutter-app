import 'dart:async';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../services/gift_service.dart';

class WalletRechargeSheet extends StatefulWidget {
  const WalletRechargeSheet({super.key});

  static const String webUnsupportedBillingMessage =
      'Google Play purchases are available in the installed Android app. Please use the Android version to recharge coins.';
  static const String nativeUnsupportedBillingMessage =
      'Google Play purchases are available in the installed Android app. Please use the Android version to recharge coins.';

  @override
  State<WalletRechargeSheet> createState() => _WalletRechargeSheetState();
}

class _WalletRechargeSheetState extends State<WalletRechargeSheet> {
  int _selectedTierIndex = 1;
  bool _isProcessing = false;
  bool _isCheckingBilling = false;
  bool _isBillingAvailable = false;
  bool _isBillingInitialized = false;
  bool _isDisposed = false;
  String? _errorMessage;
  String? _platformNoticeMessage;

  InAppPurchase? _inAppPurchase;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final GiftService _giftService = GiftService();

  bool get _isSupportedPurchasePlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final List<Map<String, dynamic>> _tiers = const [
    {
      'productId': 'vox_coins_starter_10k',
      'coins': 10000,
      'price': '\$0.99',
      'priceUsd': 0.99,
      'bonus': '+500',
    },
    {
      'productId': 'vox_coins_starter_50k',
      'coins': 50000,
      'price': '\$4.99',
      'priceUsd': 4.99,
      'bonus': '+5,000',
    },
    {
      'productId': 'vox_coins_bronze_220k',
      'coins': 220000,
      'price': '\$19.99',
      'priceUsd': 19.99,
      'bonus': '+20,000',
    },
    {
      'productId': 'vox_coins_silver_600k',
      'coins': 600000,
      'price': '\$49.99',
      'priceUsd': 49.99,
      'bonus': '+60,000',
    },
    {
      'productId': 'vox_coins_gold_1350k',
      'coins': 1350000,
      'price': '\$99.99',
      'priceUsd': 99.99,
      'bonus': '+150,000',
    },
    {
      'productId': 'vox_coins_diamond_3000k',
      'coins': 3000000,
      'price': '\$199.99',
      'priceUsd': 199.99,
      'bonus': '+400,000',
    },
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_initializeBillingSafely());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }

  /// Lazily resolves InAppPurchase.instance only on supported native Android builds.
  /// Never touches InAppPurchase.instance on Flutter Web or desktop targets.
  InAppPurchase? _resolveBillingPlugin() {
    if (!_isSupportedPurchasePlatform) {
      return null;
    }
    if (_inAppPurchase != null) {
      return _inAppPurchase;
    }
    try {
      _inAppPurchase = InAppPurchase.instance;
      return _inAppPurchase;
    } catch (e) {
      debugPrint('[WalletRecharge] InAppPurchase plugin unavailable: $e');
      return null;
    }
  }

  Future<bool> _checkBillingAvailable(InAppPurchase billing) async {
    if (!_isSupportedPurchasePlatform || _isDisposed) {
      return false;
    }
    try {
      return await billing.isAvailable();
    } catch (e) {
      debugPrint('[WalletRecharge] Billing availability check failed: $e');
      return false;
    }
  }

  void _subscribeToPurchaseStreamSafely(InAppPurchase billing) {
    if (!_isSupportedPurchasePlatform ||
        _isDisposed ||
        _subscription != null) {
      return;
    }
    try {
      _subscription = billing.purchaseStream.listen(
        _listenToPurchaseUpdated,
        onDone: () {
          _subscription?.cancel();
          _subscription = null;
        },
        onError: (Object error) {
          debugPrint('[WalletRecharge] Purchase stream error: $error');
          if (mounted && !_isDisposed) {
            setState(() {
              _isProcessing = false;
              _errorMessage = 'Google Play purchase stream error: $error';
            });
          }
        },
      );
    } catch (e) {
      debugPrint('[WalletRecharge] Failed to subscribe to purchaseStream: $e');
      if (mounted && !_isDisposed) {
        setState(() {
          _isBillingAvailable = false;
          _platformNoticeMessage =
              'Google Play Billing could not be initialized on this device.';
        });
      }
    }
  }

  Future<void> _initializeBillingSafely() async {
    if (_isBillingInitialized || _isDisposed) return;

    if (!_isSupportedPurchasePlatform) {
      _isBillingInitialized = true;
      if (mounted) {
        setState(() {
          _isCheckingBilling = false;
          _isBillingAvailable = false;
          _platformNoticeMessage = kIsWeb
              ? WalletRechargeSheet.webUnsupportedBillingMessage
              : WalletRechargeSheet.nativeUnsupportedBillingMessage;
        });
      }
      return;
    }

    _isBillingInitialized = true;
    if (mounted) {
      setState(() {
        _isCheckingBilling = true;
        _platformNoticeMessage = null;
      });
    }

    try {
      final billing = _resolveBillingPlugin();
      if (billing == null) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isCheckingBilling = false;
            _isBillingAvailable = false;
            _platformNoticeMessage =
                'Google Play Billing service could not be initialized on this device.';
          });
        }
        return;
      }

      final isAvailable = await _checkBillingAvailable(billing);
      if (!mounted || _isDisposed) return;

      if (!isAvailable) {
        setState(() {
          _isCheckingBilling = false;
          _isBillingAvailable = false;
          _platformNoticeMessage =
              'Google Play Billing is currently unavailable on this device. Please sign in to Google Play Store and try again.';
        });
        return;
      }

      _subscribeToPurchaseStreamSafely(billing);

      // Warm up product availability check safely after isAvailable() succeeds.
      final productIds =
          _tiers.map((t) => t['productId'] as String).toSet();
      final response = await _queryProductsSafely(billing, productIds);
      if (!mounted || _isDisposed) return;

      String? queryNotice;
      if (response != null && response.error != null) {
        queryNotice =
            'Unable to load Google Play products: ${response.error!.message}';
      }

      setState(() {
        _isCheckingBilling = false;
        _isBillingAvailable = true;
        if (queryNotice != null) {
          _errorMessage ??= queryNotice;
        }
      });
    } catch (e) {
      debugPrint('[WalletRecharge] Billing initialization error: $e');
      if (mounted && !_isDisposed) {
        setState(() {
          _isCheckingBilling = false;
          _isBillingAvailable = false;
          _platformNoticeMessage =
              'Google Play Billing initialization failed. Please try again.';
        });
      }
    }
  }

  Future<ProductDetailsResponse?> _queryProductsSafely(
    InAppPurchase billing,
    Set<String> productIds,
  ) async {
    if (!_isSupportedPurchasePlatform || _isDisposed) {
      return null;
    }
    final isAvailable = await _checkBillingAvailable(billing);
    if (!isAvailable || _isDisposed) {
      return null;
    }
    try {
      return await billing.queryProductDetails(productIds);
    } catch (e) {
      debugPrint('[WalletRecharge] queryProductDetails error: $e');
      return null;
    }
  }

  Future<bool> _buyConsumableSafely(
    InAppPurchase billing,
    PurchaseParam purchaseParam,
  ) async {
    if (!_isSupportedPurchasePlatform || _isDisposed) {
      return false;
    }
    try {
      return await billing.buyConsumable(
        purchaseParam: purchaseParam,
        autoConsume: false, // Server acknowledges and consumes after verification
      );
    } catch (e) {
      debugPrint('[WalletRecharge] buyConsumable error: $e');
      rethrow;
    }
  }

  Future<void> _completePurchaseSafely(PurchaseDetails purchaseDetails) async {
    if (!_isSupportedPurchasePlatform) return;
    if (!purchaseDetails.pendingCompletePurchase) return;
    final billing = _resolveBillingPlugin();
    if (billing == null) return;
    try {
      await billing.completePurchase(purchaseDetails);
    } catch (e) {
      debugPrint('[WalletRecharge] completePurchase error: $e');
    }
  }

  Future<void> _restorePurchasesSafely() async {
    if (_isProcessing || _isDisposed) return;
    if (!_isSupportedPurchasePlatform) {
      if (mounted) {
        setState(() {
          _platformNoticeMessage = kIsWeb
              ? WalletRechargeSheet.webUnsupportedBillingMessage
              : WalletRechargeSheet.nativeUnsupportedBillingMessage;
        });
      }
      return;
    }

    final billing = _resolveBillingPlugin();
    if (billing == null) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Google Play Billing is unavailable on this device.';
        });
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final isAvailable = await _checkBillingAvailable(billing);
      if (!mounted || _isDisposed) return;
      if (!isAvailable) {
        setState(() {
          _isProcessing = false;
          _isBillingAvailable = false;
          _errorMessage =
              'Google Play Billing service is currently unavailable on this device.';
        });
        return;
      }

      final opaqueAccountId = await _giftService.getBillingAccountIdentifier();
      if (!mounted || _isDisposed) return;
      await billing.restorePurchases(
        applicationUserName: opaqueAccountId,
      );
      if (mounted && !_isDisposed) {
        setState(() => _isProcessing = false);
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Unable to restore purchases: $e';
        });
      }
    }
  }

  Future<void> _listenToPurchaseUpdated(
      List<PurchaseDetails> purchaseDetailsList) async {
    if (!mounted || _isDisposed || !_isSupportedPurchasePlatform) return;

    for (final purchaseDetails in purchaseDetailsList) {
      if (!mounted || _isDisposed) return;

      if (purchaseDetails.status == PurchaseStatus.pending) {
        setState(() => _isProcessing = true);
      } else if (purchaseDetails.status == PurchaseStatus.canceled) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Purchase was cancelled before completion.';
        });
        await _completePurchaseSafely(purchaseDetails);
      } else if (purchaseDetails.status == PurchaseStatus.error) {
        setState(() {
          _isProcessing = false;
          _errorMessage = purchaseDetails.error?.message ??
              'Purchase was cancelled or failed.';
        });
        // Dismiss canceled or invalid local purchase safely
        await _completePurchaseSafely(purchaseDetails);
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
          purchaseDetails.status == PurchaseStatus.restored) {
        // CRITICAL SECURITY RULE: _verifyAndCreditPurchase calls _completePurchaseSafely
        // ONLY after the backend server returns success == true (before popping the sheet).
        // If verification fails, completePurchase is withheld so Google Play re-delivers for retry.
        await _verifyAndCreditPurchase(purchaseDetails);
      }
    }
  }

  Future<bool> _verifyAndCreditPurchase(PurchaseDetails purchaseDetails) async {
    if (!mounted || _isDisposed) return false;
    setState(() => _isProcessing = true);

    final appState = Provider.of<AppState>(context, listen: false);
    final purchaseToken =
        purchaseDetails.verificationData.serverVerificationData;
    final productId = purchaseDetails.productID;

    if (purchaseToken.trim().isEmpty || productId.trim().isEmpty) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Invalid purchase verification payload returned by Google Play.';
        });
      }
      return false;
    }

    // Send purchase token to trusted backend for Google Play Developer API verification
    final result = await _giftService.rechargeCoins(
      userId: appState.currentUser.id,
      coinsAmount: 0, // Server catalog determines coin amount
      usdCost: 0,
      productId: productId,
      purchaseToken: purchaseToken,
      packageName: 'com.voxlive.app',
      paymentGateway: 'google_play',
    );

    if (!mounted || _isDisposed) return false;
    setState(() => _isProcessing = false);

    if (result['success'] == true) {
      await _completePurchaseSafely(purchaseDetails);
      if (!mounted || _isDisposed) return true;

      final coinsCredited = result['coinsCredited'] ?? 0;
      final dataMap = result['data'] is Map
          ? Map<String, dynamic>.from(result['data'] as Map)
          : const <String, dynamic>{};
      final grantedTierLevel = dataMap['vipGrantedTierLevel'];
      final messenger = ScaffoldMessenger.maybeOf(context);
      unawaited(appState.loadVipStatus());
      Navigator.pop(context);
      messenger?.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1F1635),
          content: Text(
            grantedTierLevel != null
                ? 'Recharge Verified! +$coinsCredited Coins added · VIP $grantedTierLevel unlocked!'
                : 'Recharge Verified! +$coinsCredited Coins added to wallet.',
            style: const TextStyle(
                color: Color(0xFFF59E0B), fontWeight: FontWeight.bold),
          ),
        ),
      );
      return true;
    } else {
      final msg = result['message'] as String? ??
          'Purchase verification failed on server.';
      setState(() => _errorMessage = msg);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text(msg, style: const TextStyle(color: Colors.white)),
        ),
      );
      return false;
    }
  }

  Future<void> _initiateGooglePlayPurchase() async {
    if (_isProcessing || _isDisposed) return;

    if (!_isSupportedPurchasePlatform) {
      setState(() {
        _isProcessing = false;
        _platformNoticeMessage = kIsWeb
            ? WalletRechargeSheet.webUnsupportedBillingMessage
            : WalletRechargeSheet.nativeUnsupportedBillingMessage;
      });
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    final tier = _tiers[_selectedTierIndex];
    final productId = tier['productId'] as String;

    try {
      final billing = _resolveBillingPlugin();
      if (billing == null) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isProcessing = false;
            _isBillingAvailable = false;
            _errorMessage =
                'Google Play Billing service is currently unavailable on this device.';
          });
        }
        return;
      }

      _subscribeToPurchaseStreamSafely(billing);

      final isAvailable = await _checkBillingAvailable(billing);
      if (!mounted || _isDisposed) return;
      if (!isAvailable) {
        setState(() {
          _isProcessing = false;
          _isBillingAvailable = false;
          _errorMessage =
              'Google Play Billing service is currently unavailable on this device.';
        });
        return;
      }

      final ProductDetailsResponse? response =
          await _queryProductsSafely(billing, {productId});

      if (!mounted || _isDisposed) return;
      if (response == null) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Unable to query Google Play product catalog right now. Please try again.';
        });
        return;
      }

      if (response.error != null) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Google Play product lookup failed: ${response.error!.message}';
        });
        return;
      }

      if (response.notFoundIDs.contains(productId) ||
          response.productDetails.isEmpty) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Product "$productId" is awaiting Google Play Console review or not found in current region.';
        });
        return;
      }

      final productDetails = response.productDetails.first;

      // Obtain backend-issued opaque purchase account identifier (server-held secret, never raw UID or client salt)
      final opaqueAccountId = await _giftService.getBillingAccountIdentifier();
      if (!mounted || _isDisposed) return;
      if (opaqueAccountId == null || opaqueAccountId.isEmpty) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Could not obtain secure billing authorization from server. Please try again.';
        });
        return;
      }

      final purchaseParam = PurchaseParam(
        productDetails: productDetails,
        applicationUserName: opaqueAccountId,
      );

      final started = await _buyConsumableSafely(billing, purchaseParam);
      if (!started && mounted && !_isDisposed) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Google Play purchase request could not be started.';
        });
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Error initiating purchase: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final bool canPurchase =
        _isSupportedPurchasePlatform && _isBillingAvailable && !_isProcessing;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_rounded,
                  color: Color(0xFFF59E0B)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Coin Recharge Center',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (_isSupportedPurchasePlatform && _isBillingAvailable)
                TextButton(
                  onPressed: _isProcessing ? null : _restorePurchasesSafely,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFCBD5E1),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Restore',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                '🪙 ${appState.currentUser.coins}',
                style: const TextStyle(
                    color: Color(0xFFF59E0B), fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_platformNoticeMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF23184A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFF59E0B),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _platformNoticeMessage!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_isCheckingBilling)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.white12,
                color: Color(0xFFF59E0B),
              ),
            ),

          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade400),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      color: Colors.redAccent, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),

          // Tiers Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.15,
            ),
            itemCount: _tiers.length,
            itemBuilder: (ctx, index) {
              final tier = _tiers[index];
              final isSel = _selectedTierIndex == index;

              return GestureDetector(
                onTap: () => setState(() => _selectedTierIndex = index),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSel
                        ? const Color(0xFF2A1B54)
                        : const Color(0xFF1B1438),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSel ? const Color(0xFFF59E0B) : Colors.white12,
                      width: isSel ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '🪙 ${tier['coins']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tier['bonus'] as String,
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tier['price'] as String,
                        style: const TextStyle(
                          color: Color(0xFFF59E0B),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 20),

          // Pay Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: canPurchase
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF2B214D),
                foregroundColor:
                    canPurchase ? Colors.black : const Color(0xFFCBD5E1),
                disabledBackgroundColor: const Color(0xFF2B214D),
                disabledForegroundColor: const Color(0xFFCBD5E1),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: canPurchase ? _initiateGooglePlayPurchase : null,
              child: _isProcessing
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black),
                    )
                  : Text(
                      !_isSupportedPurchasePlatform
                          ? 'Available in Android App'
                          : (_isCheckingBilling
                              ? 'Checking Google Play Billing...'
                              : (_isBillingAvailable
                                  ? 'Recharge with Google Play (${_tiers[_selectedTierIndex]['price']})'
                                  : 'Google Play Billing Unavailable')),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
