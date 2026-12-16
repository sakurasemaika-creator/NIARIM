import 'package:flutter/services.dart';

/// Microsoft Store subscription access for the Windows build
/// (Windows.Services.Store through the runner's MethodChannel).
///
/// The official in_app_purchase plugin has no Windows implementation and
/// the community Microsoft Store plugins were too new and unverified for
/// completed subscription purchases (checked 2026-12-16), so the runner
/// implements the four StoreContext calls NIARIM needs itself:
/// associated products (prices come from the Store, never hardcoded),
/// the purchase dialog, and the customer collections ID used for
/// server-side verification. There is no client-side receipt in
/// Windows.Services.Store; Premium is granted only after the backend
/// verifies the collections ID with Microsoft (see
/// backend/src/lib/msStoreVerification.ts).
///
/// Add-on Store IDs normally come from the backend availability answer
/// so app and server cannot drift apart; these --dart-define values
/// override them for testing a Partner Center submission before the
/// backend is configured:
///
///   --dart-define=NIARIM_MSSTORE_MONTHLY_STORE_ID=9XXXXXXXXXXX
///   --dart-define=NIARIM_MSSTORE_YEARLY_STORE_ID=9XXXXXXXXXXX
abstract final class MsStoreConfig {
  static const monthlyStoreId = String.fromEnvironment(
    'NIARIM_MSSTORE_MONTHLY_STORE_ID',
  );
  static const yearlyStoreId = String.fromEnvironment(
    'NIARIM_MSSTORE_YEARLY_STORE_ID',
  );

  /// Plan product id -> Store ID from --dart-define, when both are set.
  static Map<String, String>? get definedStoreIds =>
      monthlyStoreId.isNotEmpty && yearlyStoreId.isNotEmpty
      ? const {
          'niarim_premium_monthly': monthlyStoreId,
          'niarim_premium_yearly': yearlyStoreId,
        }
      : null;
}

/// One subscription add-on as the Microsoft Store reports it.
class MsStoreProduct {
  const MsStoreProduct({
    required this.storeId,
    required this.title,
    required this.description,
    required this.formattedPrice,
    required this.rawPrice,
    required this.currencyCode,
    required this.isSubscription,
  });

  final String storeId;
  final String title;
  final String description;

  /// Localized price text from the Store (for example "¥550").
  final String formattedPrice;
  final double rawPrice;
  final String currencyCode;
  final bool isSubscription;

  /// Numeric amount out of the Store's formatted price text
  /// (StorePrice has no numeric field). Handles "¥550", "$5.49",
  /// "5,49 €" and "1.234,56 €" shapes; 0 when unreadable, which
  /// only hides the yearly per-month comparison.
  static double parseFormattedPrice(String formatted) {
    final cleaned = formatted.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (cleaned.isEmpty) return 0;
    final lastDot = cleaned.lastIndexOf('.');
    final lastComma = cleaned.lastIndexOf(',');
    String normalized;
    if (lastDot >= 0 && lastComma >= 0) {
      normalized = lastDot > lastComma
          ? cleaned.replaceAll(',', '')
          : cleaned.replaceAll('.', '').replaceAll(',', '.');
    } else if (lastComma >= 0) {
      final decimals = cleaned.length - lastComma - 1;
      normalized = decimals == 2
          ? cleaned.replaceAll(',', '.')
          : cleaned.replaceAll(',', '');
    } else {
      normalized = cleaned;
    }
    return double.tryParse(normalized) ?? 0;
  }

  static MsStoreProduct? fromChannel(Object? value) {
    if (value is! Map) return null;
    final storeId = value['storeId'];
    final formattedPrice = value['formattedPrice'];
    if (storeId is! String || storeId.isEmpty) return null;
    if (formattedPrice is! String || formattedPrice.isEmpty) return null;
    final rawPrice = value['rawPrice'];
    return MsStoreProduct(
      storeId: storeId,
      title: value['title'] is String ? value['title'] as String : '',
      description: value['description'] is String
          ? value['description'] as String
          : '',
      formattedPrice: formattedPrice,
      rawPrice: rawPrice is num && rawPrice > 0
          ? rawPrice.toDouble()
          : parseFormattedPrice(formattedPrice),
      currencyCode: value['currencyCode'] is String
          ? value['currencyCode'] as String
          : '',
      isSubscription: value['isSubscription'] == true,
    );
  }
}

/// Outcome of the Microsoft Store purchase dialog
/// (Windows.Services.Store StorePurchaseStatus).
enum MsStorePurchaseStatus {
  succeeded,
  alreadyPurchased,
  notPurchased,
  networkError,
  serverError,
  unknown,
}

abstract class MsStoreClient {
  /// Whether StoreContext can answer at all. False for unpackaged
  /// builds (no Partner Center identity) and non-Windows platforms, so
  /// the purchase UI stays safely disabled instead of crashing.
  Future<bool> isAvailable();

  /// The associated Durable add-ons matching [storeIds], with Store
  /// prices. Empty when the Store cannot answer.
  Future<List<MsStoreProduct>> getProducts(List<String> storeIds);

  /// Opens the Microsoft Store purchase dialog for one add-on.
  Future<MsStorePurchaseStatus> requestPurchase(String storeId);

  /// Microsoft Store ID key for server-side collection verification.
  /// [serviceTicket] comes from the NIARIM backend; [publisherUserId]
  /// is embedded in the key and must be the NIARIM account id.
  Future<String?> getCustomerCollectionsId({
    required String serviceTicket,
    required String publisherUserId,
  });
}

class MethodChannelMsStoreClient implements MsStoreClient {
  const MethodChannelMsStoreClient();

  static const _channel = MethodChannel('com.niarim.niarim/ms_store');

  @override
  Future<bool> isAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<MsStoreProduct>> getProducts(List<String> storeIds) async {
    try {
      final raw = await _channel.invokeListMethod<Object?>('getProducts', {
        'storeIds': storeIds,
      });
      return [
        for (final value in raw ?? const []) ?MsStoreProduct.fromChannel(value),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<MsStorePurchaseStatus> requestPurchase(String storeId) async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'requestPurchase',
        {'storeId': storeId},
      );
      return switch (raw?['status']) {
        'succeeded' => MsStorePurchaseStatus.succeeded,
        'alreadyPurchased' => MsStorePurchaseStatus.alreadyPurchased,
        'notPurchased' => MsStorePurchaseStatus.notPurchased,
        'networkError' => MsStorePurchaseStatus.networkError,
        'serverError' => MsStorePurchaseStatus.serverError,
        _ => MsStorePurchaseStatus.unknown,
      };
    } on MissingPluginException {
      return MsStorePurchaseStatus.unknown;
    } on PlatformException {
      return MsStorePurchaseStatus.unknown;
    }
  }

  @override
  Future<String?> getCustomerCollectionsId({
    required String serviceTicket,
    required String publisherUserId,
  }) async {
    try {
      final key = await _channel.invokeMethod<String>(
        'getCustomerCollectionsId',
        {'serviceTicket': serviceTicket, 'publisherUserId': publisherUserId},
      );
      return key == null || key.isEmpty ? null : key;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
