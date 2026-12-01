// タイムライン・ホームで2つの操作を続けたときにだけ出た不具合のうち、
// サービスとモデルで決まるものを見張る（画面を通した組は
// timeline_operation_pairs_test・home_operation_pairs_test）。
import 'helpers/project_storage.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(ProjectService, String)> newWork({int fps = 2}) async {
    final ps = ProjectService();
    await ps.init();
    ps.setUndoManager(UndoManager());
    final p = await ps.createProject(
      name: 'pairs',
      fps: fps,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 16,
      exportHeight: 12,
    );
    return (ps, p.id);
  }

  int lengthOf(ProjectService ps, String id) =>
      ps.projects.firstWhere((p) => p.id == id).durationSeconds;

  test(
    'the work\'s length follows scenes added, duplicated and removed',
    () async {
      final (ps, id) = await newWork();
      final first = ps.scenesOf(id).first.id;
      // 2 frames at 2 fps.
      expect(ps.frameCount(id, first), 2);
      expect(lengthOf(ps, id), 1);

      final added = ps.addScene(id);
      expect(ps.totalFrameCount(id), 3);
      expect(lengthOf(ps, id), 2, reason: 'addScene');

      final copy = ps.duplicateScene(id, first)!;
      expect(ps.totalFrameCount(id), 5);
      expect(lengthOf(ps, id), 3, reason: 'duplicateScene');

      ps.removeScenes(id, [copy.id, added.id]);
      expect(ps.totalFrameCount(id), 2);
      expect(lengthOf(ps, id), 1, reason: 'removeScenes');
    },
  );

  test(
    'a frame keeps who it is through inserts, deletes and reorders',
    () async {
      final (ps, id) = await newWork(fps: 4);
      final scene = ps.scenesOf(id).first.id;
      List<Frame> frames() => ps.scenesOf(id).first.frames;
      // 4 frames: remember the third one.
      final third = frames()[2].identity;
      expect(frames().map((f) => f.identity).toSet().length, 4);

      ps.removeFrame(id, scene, 0);
      expect(identical(frames()[1].identity, third), isTrue, reason: 'delete');

      ps.duplicateFrame(id, scene, 0);
      expect(identical(frames()[2].identity, third), isTrue, reason: 'insert');
      expect(
        identical(frames()[1].identity, frames()[0].identity),
        isFalse,
        reason: 'a duplicate is another frame',
      );

      ps.reorderFrames(id, scene, [2, 0, 1, 3]);
      expect(identical(frames()[0].identity, third), isTrue, reason: 'reorder');

      ps.addFrame(id, scene);
      expect(identical(frames()[0].identity, third), isTrue, reason: 'append');
    },
  );

  test(
    'renaming moves the update time at once (the list re-sorts now)',
    () async {
      final (ps, id) = await newWork();
      await ps.saveProject(id);
      final before = ps.projects.firstWhere((p) => p.id == id).updatedAt;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      var notifiedAt = before;
      void listener() =>
          notifiedAt = ps.projects.firstWhere((p) => p.id == id).updatedAt;
      ps.addListener(listener);
      await ps.renameProject(id, 'renamed');
      ps.removeListener(listener);
      expect(notifiedAt.isAfter(before), isTrue);
    },
  );
}
