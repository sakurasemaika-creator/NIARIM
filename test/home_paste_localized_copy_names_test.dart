import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:provider/provider.dart';

import 'helpers/home_clipboard_harness.dart';

/// ホームの貼り付けで作る複製の名前は、画面の言語の印と番号（DISC105）。
///
/// 以前はホームの貼り付け・作品フォルダの複製が日本語の「(コピー)」を
/// 手書きしていて、どの言語でも「名前 (コピー)」になった。今は作品・
/// フォルダ・作品一覧のフォルダのどれも`numberedCopyName`の決まり
/// （仏語は「(copie)」「(copie 2)」、複製の複製も元の名前に番号）で付ける。
/// フォルダの中の作品は元の名前のまま。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fr: pasting a work, a folder and a works folder twice names '
      'the copies « (copie) » and « (copie 2) »', (tester) async {
    final home = await HomeClipboardHarness.open(
      tester,
      language: 'fr',
      exports: ['clip.mp4'],
    );
    final projects = home.projects;
    await home.addWork('pomme');
    final box = await home.addFolder('Boîte');
    await home.addWork('banane', folderId: box.id);

    await home.copy(['pomme', 'Boîte']);
    await home.paste();
    await home.paste();
    await home.waitFor(
      () => projects.projects.length == 6 && projects.folders.length == 3,
    );
    expect(
      {
        for (final p in projects.projects)
          if (p.folderId == null) p.name,
      },
      {'pomme', 'pomme (copie)', 'pomme (copie 2)'},
    );
    expect(projects.folders.map((f) => f.name).toSet(), {
      'Boîte',
      'Boîte (copie)',
      'Boîte (copie 2)',
    });
    // The works inside a copied folder keep their names.
    for (final folder in projects.folders) {
      expect(
        [
          for (final p in projects.projects)
            if (p.folderId == folder.id) p.name,
        ],
        ['banane'],
        reason: 'the work inside ${folder.name}',
      );
    }

    // A works folder (the Works tab) is copied the same way.
    final works = tester
        .element(find.byType(Scaffold).first)
        .read<WorkFolderService>();
    final clips = (await tester.runAsync(() => works.createFolder('Clips')))!;
    await tester.runAsync(() => works.moveFileToFolder('clip.mp4', clips.id));
    await home.showTab(1);
    await tester.longPress(find.text('Clips').first);
    await home.settle();
    await home.copySelection();
    await home.paste();
    await home.waitFor(() => works.folders.length == 2);
    // The first copy has written its files.
    await home.settleIo(10);
    await home.paste();
    await home.waitFor(() => works.folders.length == 3);
    expect(works.folders.map((f) => f.name).toSet(), {
      'Clips',
      'Clips (copie)',
      'Clips (copie 2)',
    });
    expect(tester.takeException(), isNull);
    await home.close();
  });
}
