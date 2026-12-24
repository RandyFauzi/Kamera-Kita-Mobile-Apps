import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/upload_queue.dart';

void main() {
  group('AccountClipHistory isolation & multi-device merge', () {
    test('hides local clips owned by another account', () {
      final localClips = [
        {
          'id': 'clip-a',
          'time': 2000,
          'directory': '/clips/clip-a',
          'task': 'Drawing',
          'duration_ms': 440000,
          'uploaded': true,
          'owner_user_id': '1',
          'owner_email': 'akun1@gmail.com',
        },
        {
          'id': 'clip-b',
          'time': 3000,
          'directory': '/clips/clip-b',
          'task': 'Woodworking',
          'duration_ms': 120000,
          'uploaded': false,
          'owner_user_id': '2',
          'owner_email': 'akun2@gmail.com',
        },
      ];

      final mergedForB = AccountClipHistory.mergeLocalAndServer(
        localClips: localClips,
        serverSnapshot: const ServerClipsSnapshot(fetchedFromServer: true),
        currentUser: {'id': 2, 'email': 'akun2@gmail.com'},
      );

      expect(mergedForB.map((e) => e['id']), ['clip-b']);
      expect(mergedForB.first['is_local'], true);
    });

    test('hides legacy clips (uploaded or draft) that do not belong to current account server history', () {
      final legacyLocalClips = [
        {
          'id': 'legacy-uploaded-by-a',
          'time': 5000,
          'directory': '/clips/legacy-uploaded-by-a',
          'task': 'Drawing',
          'duration_ms': 440000,
          'uploaded': true,
        },
        {
          'id': 'legacy-draft-by-a',
          'time': 6000,
          'directory': '/clips/legacy-draft-by-a',
          'task': 'Drawing',
          'duration_ms': 10000,
          'uploaded': false,
        },
      ];

      final mergedForB = AccountClipHistory.mergeLocalAndServer(
        localClips: legacyLocalClips,
        serverSnapshot: const ServerClipsSnapshot(
          byId: {},
          fetchedFromServer: true,
        ),
        currentUser: {'id': 2, 'email': 'akun2@gmail.com'},
      );

      expect(mergedForB, isEmpty);

      final mergedForA = AccountClipHistory.mergeLocalAndServer(
        localClips: legacyLocalClips,
        serverSnapshot: ServerClipsSnapshot(
          byId: {
            'legacy-uploaded-by-a': ServerClipStatus(
              clipId: 'legacy-uploaded-by-a',
              taskName: 'Drawing',
              qcStatus: 'pending',
              qcLabel: 'Menunggu review',
              durationSeconds: 440,
              receivedAt: DateTime.fromMillisecondsSinceEpoch(5000),
            ),
          },
          fetchedFromServer: true,
        ),
        currentUser: {'id': 1, 'email': 'akun1@gmail.com'},
      );

      expect(mergedForA.map((e) => e['id']), ['legacy-uploaded-by-a']);
      expect(mergedForA.first['is_local'], true);
    });

    test('merges cloud-only clips recorded on other devices and sorts newest first', () {
      final localClips = [
        {
          'id': 'local-clip-1',
          'time': 10000,
          'directory': '/clips/local-clip-1',
          'task': 'Soldering',
          'duration_ms': 300000,
          'uploaded': true,
          'owner_user_id': '1',
        },
      ];

      final serverSnapshot = ServerClipsSnapshot(
        fetchedFromServer: true,
        byId: {
          'local-clip-1': ServerClipStatus(
            clipId: 'local-clip-1',
            taskName: 'Soldering',
            qcStatus: 'approved',
            qcLabel: 'Disetujui',
            durationSeconds: 300,
            receivedAt: DateTime.fromMillisecondsSinceEpoch(10000),
          ),
          'other-device-clip': ServerClipStatus(
            clipId: 'other-device-clip',
            taskName: 'Watch repair',
            qcStatus: 'pending',
            qcLabel: 'Menunggu review',
            durationSeconds: 600,
            receivedAt: DateTime.fromMillisecondsSinceEpoch(20000),
          ),
        },
      );

      final merged = AccountClipHistory.mergeLocalAndServer(
        localClips: localClips,
        serverSnapshot: serverSnapshot,
        currentUser: {'id': 1, 'email': 'akun1@gmail.com'},
      );

      expect(merged.map((e) => e['id']), ['other-device-clip', 'local-clip-1']);
      expect(merged.first['is_local'], false);
      expect(merged.first['task'], 'Watch repair');
      expect(merged.first['duration_ms'], 600000);
      expect(merged.last['is_local'], true);
    });
  });
}
