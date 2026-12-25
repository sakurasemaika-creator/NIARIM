import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_share_channel.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

/// 読み込む共有カードを返すファイル選択。
class _Picker extends FilePicker {
  List<PlatformFile> files = const [];

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult(files);
}

Future<PlatformFile> _card(AutofillPreset preset, AppLocalizations l10n) async {
  final file = await SharedAssetCardService.makeSettingsCard(
    kind: 'autofill',
    name: preset.name,
    settings: preset.toSharedJson(),
    l10n: l10n,
  );
  final bytes = await file.readAsBytes();
  return PlatformFile(
    name: '${preset.name}.png',
    size: bytes.length,
    bytes: bytes,
  );
}

/// 共有カードで自動塗り設定だけを行き来させるときも、設定はIDのまま入り、同じ
/// IDで中身の違う設定は「上書きして更新」か「別の設定として追加」かを選べる
/// （以前はいつも新しいIDで足し、作品のレイヤーは前の設定を指したままだった）。
void main() {
  final share = FakeShareChannel();
  final picker = _Picker();

  setUp(() {
    share.install();
    FilePicker.platform = picker;
    SharedPreferences.setMockInitialValues({
      'language': 'ja',
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
  });
  tearDown(share.remove);

  testWidgets('importing a share card keeps IDs and asks only when the content '
      'differs', (tester) async {
    tester.view.physicalSize = const Size(450, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AutofillPresetScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final screen = tester.element(find.byType(AutofillPresetScreen));
    final l10n = AppLocalizations.of(screen)!;
    final service = screen.read<AutofillPresetService>();

    // 存在するだけでは押せない：開く動きの途中のシート行は画面の外に
    // あり、中心を押しても当たらない（readiness #818 shard10では行の
    // 中心がy=1284・画面高1200でタップが外れ、読み込み自体が始まらな
    // かった）。固定時間待つのではなく、実際に当たる状態になるまで
    // 小刻みにpumpしてから押す。
    Future<void> tapWhenHittable(Finder finder, String reason) async {
      for (var i = 0; i < 100 && finder.hitTestable().evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder.hitTestable(), findsOneWidget, reason: reason);
      await tester.tap(finder.hitTestable());
    }

    Future<void> import(List<AutofillPreset> presets, {String? answer}) async {
      // カード作りは画像の描き出し・ファイル書き込み・保存先の取得という
      // 実非同期の仕事。testWidgetsのFakeAsyncの中で直接awaitすると、
      // 完了の知らせがpumpまで届かず待ち続けてしまう（readiness #817
      // shard10で10分タイムアウト）ので、実時間の側で作る。
      picker.files = [
        for (final p in presets) (await tester.runAsync(() => _card(p, l10n)))!,
      ];
      final success = find.text(
        l10n.autofillPresetImportSuccessSnackbar(presets.length),
      );
      // 前の読み込みの成功の知らせ（同じ文言）が残っていると、今回の
      // 結果待ちがそれを見て即座に抜けてしまう（#818ではタップが外れた
      // のに待ちが0回で終わり、ダイアログ無しで落ちた）。今回の結果と
      // 区別できるよう、始める前に消えている状態まで待つ。
      for (var i = 0; i < 100 && success.evaluate().isNotEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(success, findsNothing, reason: '前の成功の知らせが消えている');
      await tapWhenHittable(find.byType(FloatingActionButton), '＋ボタンが押せる');
      // ＋ボタンのシートの読み込み行は、共有カード統一後の
      // 「共有カードを読み込む」（旧「読み込み」の行は無い）。
      await tapWhenHittable(
        find.text(l10n.timelineEffectScatterImportCard),
        '共有カードを読み込む行が押せる',
      );
      final ask = find.byKey(const Key('autofillShareConflictDialog'));
      // 読み込みの結果（聞くダイアログか成功の知らせ）が出るまで待つ。
      for (
        var i = 0;
        i < 50 && ask.evaluate().isEmpty && success.evaluate().isEmpty;
        i++
      ) {
        await pumpRealAsync(tester, const Duration(milliseconds: 200));
      }
      if (answer == null) {
        expect(ask, findsNothing);
      } else {
        expect(ask, findsOneWidget);
        // 作品と一緒ではないので、受け取った作品のことは言わない。
        expect(
          find.text(l10n.autofillShareConflictAddNewWorkHint),
          findsNothing,
        );
        // ダイアログの選択肢も、実際に当たる状態になってから押す。
        await tapWhenHittable(find.byKey(Key(answer)), '競合ダイアログの選択肢が押せる');
        for (var i = 0; i < 50 && success.evaluate().isEmpty; i++) {
          await pumpRealAsync(tester, const Duration(milliseconds: 200));
        }
      }
      expect(success, findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    }

    // この端末に無い設定はIDのまま足す。
    const team = AutofillPreset(
      id: 'team_preset',
      name: 'チームの子',
      parts: [AutofillPart(id: 'team_skin', name: '肌', color: 0xFFFFD5B0)],
    );
    await import([team]);
    expect(service.findPart('team_skin')?.color, 0xFFFFD5B0);
    final count = service.presets.length;

    // 同じ中身は聞かずにそのまま使う。
    await import([team]);
    expect(service.presets.length, count);

    // 色を変えた同じ設定は聞く。上書きすると、IDとパーツのIDはそのまま。
    final recoloured = team.copyWith(
      parts: [team.parts.single.copyWith(color: 0xFF3290CE)],
    );
    await import([recoloured], answer: 'autofillShareOverwrite');
    expect(service.presets.length, count);
    expect(service.findPart('team_skin')?.color, 0xFF3290CE);

    // この端末でパーツを足した後に同じ共有カードを読み込み直しても、聞かず、
    // この端末だけのパーツも消さない。
    final here = service.presets.singleWhere((p) => p.id == team.id);
    await tester.runAsync(
      () => service.updatePreset(
        here.copyWith(
          parts: [
            ...here.parts,
            const AutofillPart(id: 'team_mine', name: '目', color: 0xFF0000FF),
          ],
        ),
      ),
    );
    await import([recoloured]);
    expect(service.presets.length, count);
    expect(service.findPart('team_mine')?.color, 0xFF0000FF);
    expect(service.findPart('team_skin')?.color, 0xFF3290CE);

    // 別の設定として追加すると、この端末の設定は変えない。
    await import([
      team.copyWith(parts: [team.parts.single.copyWith(color: 0xFF00AA00)]),
    ], answer: 'autofillShareAddNew');
    expect(service.presets.length, count + 1);
    expect(service.findPart('team_skin')?.color, 0xFF3290CE);
    expect(
      service.presets.last.parts.single.color,
      0xFF00AA00,
      reason: '新しい設定として足した',
    );
  });
}
