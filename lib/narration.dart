import 'package:flutter/material.dart';

const narrationRules = {
  'same_picture': 'Gambar sama dengan video asli, urutan tindakan utuh.',
  'voice': 'Suara manusia asli, audio asli dibisukan, tanpa TTS atau naskah buatan AI.',
  'timing': 'Setiap tindakan selesai dahulu, baru dijelaskan (Say-After-Act).',
  'steps': 'Gerakan tangan, alat, perubahan objek dan kesalahan dijelaskan berurutan, dengan istilah konsisten.',
  'style': 'Sekitar 80% waktu untuk langkah (orang pertama, lampau) dan 20% untuk suasana (orang pertama, kini).',
  'sound': 'Suara jelas dengan kebisingan minimal, tanpa obrolan pengisi atau data pribadi.',
};

Map<String, bool?> narrationChecks(Map review, num durationMs) {
  final words = review['words'] as int?;
  final relevant = review['relevant'] as int?;
  final silence = review['silence'] as num?;
  return {
    'Rata-rata minimal 40 kata/menit': words == null || durationMs <= 0
        ? null
        : words * 60000 / durationMs >= 40,
    'Minimal 80% kata menjelaskan langkah atau suasana':
        relevant == null || words == null
        ? null
        : words > 0 && relevant <= words && relevant / words >= .8,
    'Jeda hening terpanjang maksimal 30 detik': silence == null
        ? null
        : silence <= 30,
    for (final item in narrationRules.entries)
      item.value: review[item.key] as bool?,
  };
}

class NarrationForm extends StatefulWidget {
  const NarrationForm({
    super.key,
    required this.initial,
    required this.durationMs,
  });
  final Map initial;
  final num durationMs;
  @override
  State<NarrationForm> createState() => _NarrationFormState();
}

class _NarrationFormState extends State<NarrationForm> {
  final form = GlobalKey<FormState>();
  late final draft = Map<String, dynamic>.from(widget.initial);
  static const fields = {
    'words': 'Jumlah semua kata yang diucapkan',
    'relevant': 'Jumlah kata narasi langkah atau suasana',
    'silence': 'Jeda tanpa ucapan terpanjang (detik)',
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Periksa narasi')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Dengarkan video final. Catat jumlah kata dari ucapan atau transkripnya dan ukur jeda, termasuk awal dan akhir klip.',
          ),
          for (final entry in fields.entries)
            TextFormField(
              initialValue: draft[entry.key]?.toString(),
              decoration: InputDecoration(labelText: entry.value),
              keyboardType: TextInputType.numberWithOptions(
                decimal: entry.key == 'silence',
              ),
              onChanged: (v) {
                draft[entry.key] = entry.key == 'silence'
                    ? double.tryParse(v.replaceAll(',', '.'))
                    : int.tryParse(v);
              },
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = draft[entry.key] as num?;
                if (n == null || !n.isFinite || n < 0) {
                  return 'Masukkan angka yang valid';
                }
                if (entry.key == 'relevant' &&
                    (draft['words'] == null || n > draft['words'])) {
                  return 'Periksa jumlah kata total';
                }
                if (entry.key == 'silence' && n * 1000 > widget.durationMs) {
                  return 'Jeda melebihi durasi klip';
                }
                return null;
              },
            ),
          for (final rule in narrationRules.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(rule.value),
              subtitle: DropdownButton<bool>(
                hint: const Text('Belum diperiksa'),
                value: draft[rule.key],
                items: const [
                  DropdownMenuItem(value: true, child: Text('Sesuai')),
                  DropdownMenuItem(
                    value: false,
                    child: Text('Perlu perbaikan'),
                  ),
                ],
                onChanged: (v) => setState(() => draft[rule.key] = v),
              ),
            ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, draft);
            },
            child: const Text('Simpan hasil pemeriksaan'),
          ),
        ],
      ),
    ),
  );
}
