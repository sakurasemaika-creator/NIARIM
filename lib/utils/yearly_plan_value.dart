import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';

/// 年額プランの1か月あたりの額と、月額プランを12か月払うより安くなる額
/// （所有者の依頼、2026-12-02「月あたりの額とお得になる額を出してください」）。
///
/// 額は店（Google Play）が返した価格（[ProductDetails.rawPrice]と通貨）から
/// 計算し、表示言語の通貨の書き方（記号の位置・桁区切り・その通貨の小数の
/// 桁）で書く。記号は店の価格の文と同じもの（「US$」「￥」など）を使い、
/// 並んで出る価格と食い違わないようにする（読み取れなければその通貨の
/// 短い記号）。価格を読めていない・通貨が違う・安くならないときは、その行を
/// 出さない（数を作らない）。
@immutable
class YearlyPlanValue {
  const YearlyPlanValue({required this.perMonth, this.saving});

  /// 年額÷12（その通貨の小数の桁で丸めた額）。
  final String perMonth;

  /// 月額×12−年額。月額を読めていない・通貨が違う・0以下ならnull。
  final String? saving;

  static YearlyPlanValue? of({
    required ProductDetails? yearly,
    required ProductDetails? monthly,
    required Locale locale,
  }) {
    if (yearly == null || !(yearly.rawPrice > 0)) return null;
    final NumberFormat format;
    try {
      final localeName = Intl.verifiedLocale(
        locale.toString(),
        NumberFormat.localeExists,
        onFailure: (_) => 'en',
      );
      final simple = NumberFormat.simpleCurrency(
        locale: localeName,
        name: yearly.currencyCode,
      );
      format = NumberFormat.currency(
        locale: localeName,
        name: yearly.currencyCode,
        symbol: storeSymbolOf(yearly.price) ?? simple.currencySymbol,
        decimalDigits: simple.decimalDigits,
      );
    } catch (_) {
      return null;
    }
    final scale = math.pow(10, format.decimalDigits ?? 2);
    double rounded(double value) => (value * scale).round() / scale;
    String? saving;
    if (monthly != null &&
        monthly.currencyCode == yearly.currencyCode &&
        monthly.rawPrice > 0) {
      final amount = rounded(monthly.rawPrice * 12 - yearly.rawPrice);
      if (amount > 0) saving = format.format(amount);
    }
    return YearlyPlanValue(
      perMonth: format.format(rounded(yearly.rawPrice / 12)),
      saving: saving,
    );
  }

  /// 店の価格の文（「US$39.99」「4.800 ₫」「￥4,800」）から、数・空白・
  /// 区切りを除いた通貨の記号。記号らしい短さ（4字まで）でなければnull。
  @visibleForTesting
  static String? storeSymbolOf(String price) {
    final symbol = price.replaceAll(
      RegExp(r"[0-9\s\u00a0\u202f.,\u2019'\-]"),
      '',
    );
    if (symbol.isEmpty || symbol.characters.length > 4) return null;
    return symbol;
  }
}
