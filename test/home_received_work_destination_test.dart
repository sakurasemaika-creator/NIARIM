import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/archive_security.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/shared_direction_switch.dart';

import 'helpers/home_clipboard_harness.dart';

/// ほかのアプリから受け取った作品（.niashare）は「共有」の「受け取ったもの」へ
/// 入る。以前は確かめの文が「通常プロジェクトとして保存しますか？」、知らせが
/// 「プロジェクトタブへ追加しました」で、作品はプロジェクトのタブに無く、
/// どこへ入ったか分からなかった。取り込んだら入った所を出す。
void main() {
  testWidgets('a received work says where it went and shows it there', (
    tester,
  ) async {
    ArchiveSecurity.debugReceivedWorkBudget = 1024 * 1024 * 1024;
    addTearDown(() => ArchiveSecurity.debugReceivedWorkBudget = null);
    const channel = MethodChannel('com.niarim.niarim/share_intent');
    const uri = 'content://test/received.niashare';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var sharedBytes = Uint8List(0);
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getInitialUri':
          return null;
        case 'copyUri':
          final args = call.arguments as Map;
          File(args['path'] as String).writeAsBytesSync(sharedBytes);
          return sharedBytes.length;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final home = await HomeClipboardHarness.open(
      tester,
      size: const Size(360, 780),
    );
    final l10n = home.l10n;

    // 送り手の作品から共有ファイルを作り、送り手の作品はゴミ箱へ移す
    // （受け取った作品と同じ名前がプロジェクトのタブに残らないように）。
    const name = '受け取る作品';
    final source = await home.addWork(name);
    sharedBytes = (await tester.runAsync(() async {
      final archive = await home.projects.createOutgoingShare(project: source);
      final bytes = await archive.readAsBytes();
      await home.projects.deleteProject(source.id);
      return bytes;
    }))!;
    await home.settleIo();

    // 共有のタブで「自分が作成したもの」を選んでから、プロジェクトのタブへ戻る。
    await home.showTab(2);
    await tester.tap(find.text(l10n.homeSharedCreatedFilter));
    await home.settle();
    expect(
      tester.widget<SharedDirectionSwitch>(find.byType(SharedDirectionSwitch)),
      isA<SharedDirectionSwitch>().having((s) => s.outgoing, 'outgoing', true),
    );
    await home.showTab(0);

    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('onSharedFile', uri)),
      null,
    );
    final save = find.widgetWithText(FilledButton, l10n.commonSave);
    await home.waitFor(() => save.hitTestable().evaluate().isNotEmpty);
    await home.settle();
    // 確かめの文は入る所を言う。
    final question = l10n.homeShareFileDialogContent;
    expect(find.text(question), findsOneWidget);
    expect(question, contains(l10n.homeSharedReceivedFilter));
    expect(question, contains(l10n.homeTabShared));
    await tester.tap(save);
    await home.waitFor(
      () =>
          home.projects.shared.length == 1 &&
          home.snackText() == l10n.homeSharedImportedSnackbar,
      reason: 'the work was not received',
    );
    await home.settleIo();
    await home.settle();

    // 知らせは入った所を言う。
    final notice = l10n.homeSharedImportedSnackbar;
    expect(notice, contains(l10n.homeSharedReceivedFilter));
    expect(notice, contains(l10n.homeTabShared));
    expect(
      l10n.homeSharedImportedWithAutofillSnackbar,
      contains(l10n.homeSharedReceivedFilter),
    );
    // 共有のタブの「受け取ったもの」に、受け取った作品が見えている。
    expect(
      tester.widget<SharedDirectionSwitch>(find.byType(SharedDirectionSwitch)),
      isA<SharedDirectionSwitch>().having((s) => s.outgoing, 'outgoing', false),
    );
    expect(
      find
          .descendant(of: find.byType(SharedScreen), matching: find.text(name))
          .hitTestable(),
      findsWidgets,
    );
    await home.close();
  });
}
