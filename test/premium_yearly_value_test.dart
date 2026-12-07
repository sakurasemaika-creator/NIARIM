import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/premium/premium_screen.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/utils/yearly_plan_value.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 年額プランのカードに、1か月あたりの額と、月額プランの12か月分より安い額を
// 出す（所有者の依頼、2026-12-02「月あたりの額とお得になる額を出してください」）。
// 額は店の価格から計算し、表示言語の通貨の書き方で書く。
// 円の値は実際の価格（月額550円・年額5,500円、税込）。ほかの通貨は年額を月額の
// 10倍にした例で、実際の価格ではない。

ProductDetails _product(String id, String price, double raw, String currency) =>
    ProductDetails(
      id: id,
      title: 'NIARIM Premium',
      description: '',
      price: price,
      rawPrice: raw,
      currencyCode: currency,
    );

ProductDetails _yearly(String price, double raw, String currency) =>
    _product(PremiumService.yearlyProductId, price, raw, currency);

ProductDetails _monthly(String price, double raw, String currency) =>
    _product(PremiumService.monthlyProductId, price, raw, currency);

class _Store extends PremiumService {
  _Store(this.products);

  @override
  bool get storeAvailable => true;
  @override
  final List<ProductDetails> products;
}

void main() {
  group('YearlyPlanValue', () {
    test('divides the yearly price by 12 and compares with 12 months', () {
      final yen = YearlyPlanValue.of(
        yearly: _yearly('￥5,500', 5500, 'JPY'),
        monthly: _monthly('￥550', 550, 'JPY'),
        locale: const Locale('ja'),
      )!;
      expect(yen.perMonth, '￥458');
      expect(yen.saving, '￥1,100');

      final dollars = YearlyPlanValue.of(
        yearly: _yearly(r'$49.90', 49.90, 'USD'),
        monthly: _monthly(r'$4.99', 4.99, 'USD'),
        locale: const Locale('en'),
      )!;
      expect(dollars.perMonth, r'$4.16');
      expect(dollars.saving, r'$9.98');

      final won = YearlyPlanValue.of(
        yearly: _yearly('₩55,000', 55000, 'KRW'),
        monthly: _monthly('₩5,500', 5500, 'KRW'),
        locale: const Locale('ko'),
      )!;
      expect(won.perMonth, '₩4,583');
      expect(won.saving, '₩11,000');
    });

    test('writes the amount the way the display language writes money', () {
      final euros = YearlyPlanValue.of(
        yearly: _yearly('44,90 €', 44.90, 'EUR'),
        monthly: _monthly('4,49 €', 4.49, 'EUR'),
        locale: const Locale('fr'),
      )!;
      expect(euros.perMonth, '3,74 €');
      expect(euros.saving, '8,98 €');

      // 記号は店の価格の文と同じもの（並んで出る価格と食い違わない）。
      final storeDollars = YearlyPlanValue.of(
        yearly: _yearly(r'US$49.90', 49.90, 'USD'),
        monthly: _monthly(r'US$4.99', 4.99, 'USD'),
        locale: const Locale('ja'),
      )!;
      expect(storeDollars.perMonth, r'US$4.16');
      expect(storeDollars.saving, r'US$9.98');
    });

    test('shows nothing it cannot work out from the store', () {
      expect(
        YearlyPlanValue.of(
          yearly: null,
          monthly: _monthly('￥550', 550, 'JPY'),
          locale: const Locale('ja'),
        ),
        isNull,
      );
      expect(
        YearlyPlanValue.of(
          yearly: _yearly('￥0', 0, 'JPY'),
          monthly: null,
          locale: const Locale('ja'),
        ),
        isNull,
      );
      // 月額を読めていない・通貨が違う・安くならないときは、お得な額を出さない。
      for (final monthly in [
        null,
        _monthly(r'$4.99', 4.99, 'USD'),
        _monthly('￥458', 458, 'JPY'),
        _monthly('￥400', 400, 'JPY'),
      ]) {
        final value = YearlyPlanValue.of(
          yearly: _yearly('￥5,500', 5500, 'JPY'),
          monthly: monthly,
          locale: const Locale('ja'),
        )!;
        expect(value.perMonth, '￥458');
        expect(value.saving, isNull, reason: '${monthly?.price}');
      }
    });

    test('reads the currency mark out of the store price', () {
      expect(YearlyPlanValue.storeSymbolOf(r'US$49.90'), r'US$');
      expect(YearlyPlanValue.storeSymbolOf('4.800 ₫'), '₫');
      expect(YearlyPlanValue.storeSymbolOf('1 234,50 zł'), 'zł');
      expect(YearlyPlanValue.storeSymbolOf('49.90'), isNull);
      expect(YearlyPlanValue.storeSymbolOf('49.90 dollars'), isNull);
    });
  });

  Future<AppLocalizations> show(
    WidgetTester tester,
    List<ProductDetails> products, {
    Locale locale = const Locale('ja'),
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = _Store(products);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PremiumService>.value(value: store),
          ChangeNotifierProvider(create: (_) => SettingsService()),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PremiumScreen(),
        ),
      ),
    );
    return AppLocalizations.of(tester.element(find.byType(PremiumScreen)))!;
  }

  final perMonth = find.byKey(
    const Key('premiumPerMonth.${PremiumService.yearlyProductId}'),
  );
  final saving = find.byKey(
    const Key('premiumSaving.${PremiumService.yearlyProductId}'),
  );

  testWidgets('the yearly card shows the monthly amount and the saving', (
    tester,
  ) async {
    final words = await show(tester, [
      _monthly('￥550', 550, 'JPY'),
      _yearly('￥5,500', 5500, 'JPY'),
    ]);
    await tester.ensureVisible(saving);
    await tester.pump();
    expect(find.text(words.premiumYearlyPerMonth('￥458')), findsOneWidget);
    expect(find.text(words.premiumYearlySaving('￥1,100')), findsOneWidget);
    // 月額プランのカードには出さない。
    expect(
      find.byKey(
        const Key('premiumPerMonth.${PremiumService.monthlyProductId}'),
      ),
      findsNothing,
    );
    // 2つとも年額プランのカードの中。
    final card = find.ancestor(
      of: find.text('￥5,500'),
      matching: find.byType(InkWell),
    );
    for (final line in [perMonth, saving]) {
      expect(find.descendant(of: card, matching: line), findsOneWidget);
    }
    // 1か月あたりの額は価格の下で右にそろえる。
    expect(
      tester.getRect(perMonth).right,
      closeTo(tester.getRect(find.text('￥5,500')).right, 1),
    );
    expect(
      tester.getRect(perMonth).top,
      greaterThanOrEqualTo(tester.getRect(find.text('￥5,500')).bottom - 1),
    );
  });

  testWidgets('without the store prices the lines are not shown', (
    tester,
  ) async {
    await show(tester, [_monthly('￥550', 550, 'JPY')]);
    expect(perMonth, findsNothing);
    expect(saving, findsNothing);
  });

  testWidgets('a narrow screen with large text keeps every line in the card', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final locale in const [
      Locale('ja'),
      Locale('en'),
      Locale('es'),
      Locale('fr'),
      Locale('ko'),
      Locale('zh'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    ]) {
      await show(tester, [
        _monthly('4,49 €', 4.49, 'EUR'),
        _yearly('44,90 €', 44.90, 'EUR'),
      ], locale: locale);
      await tester.ensureVisible(saving);
      await tester.pump();
      final card = tester.getRect(
        find.ancestor(of: saving, matching: find.byType(InkWell)),
      );
      for (final line in [perMonth, saving]) {
        final rect = tester.getRect(line);
        expect(card.contains(rect.topLeft), isTrue, reason: '$locale');
        expect(card.contains(rect.bottomRight - const Offset(1, 1)), isTrue);
      }
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });
}
