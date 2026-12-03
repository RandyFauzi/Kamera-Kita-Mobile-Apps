import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/task_catalog.dart';

void main() {
  test('TaskDefinition.fromJson parses dashboard API payload', () {
    final task = TaskDefinition.fromJson({
      'id': 'task-42',
      'task_name': 'Kelistrikan Panel',
      'category': 'Electrical',
      'estimated_minutes': 15,
      'max_duration_minutes': 30,
      'team_name': 'Tim Elektrik Jakarta',
      'video_preview_url': 'https://cdn.kamerakita.ai/previews/panel.mp4',
      'steps': [
        'Matikan MCB utama sebelum membuka panel',
        'Rapikan kabel sesuai kode warna',
      ],
      'donts': [
        'Jangan menyentuh terminal aktif tanpa isolasi',
      ],
    });

    expect(task.id, 'task-42');
    expect(task.taskName, 'Kelistrikan Panel');
    expect(task.category, 'Electrical');
    expect(task.estimatedMinutes, 15);
    expect(task.maxDurationMinutes, 30);
    expect(task.teamName, 'Tim Elektrik Jakarta');
    expect(
      task.videoPreviewUrl,
      'https://cdn.kamerakita.ai/previews/panel.mp4',
    );
    expect(task.steps, hasLength(2));
    expect(task.donts, ['Jangan menyentuh terminal aktif tanpa isolasi']);
  });

  test('TaskCatalogRepository.fallbackCatalog provides complete task guides', () {
    final catalog = TaskCatalogRepository.fallbackCatalog();
    expect(catalog, isNotEmpty);
    for (final task in catalog) {
      expect(task.taskName, isNotEmpty);
      expect(task.steps, isNotEmpty);
      expect(task.donts, isNotEmpty);
      expect(task.maxDurationMinutes, greaterThanOrEqualTo(task.estimatedMinutes));
    }
  });
}
