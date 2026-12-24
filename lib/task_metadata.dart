import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'capture_theme.dart';

const activities = {
  'Repairs and DIY': 'Home repair|Appliance repair|Gardening and farming|Grafting and plant propagation|Furniture assembly|Woodworking|Plumbing|Electrical work|Bicycle maintenance and tuning',
  'Textile and craft arts': 'Sewing|Embroidery|Knitting|Crocheting|Loom weaving|Basketry and cane weaving|Batik dyeing|Leathercraft|Bookbinding|Jewellery making|Pottery and ceramics',
  'Professional trades and industrial': 'Automotive repair and maintenance|Tyre repair and mounting|Warehousing and logistics|Construction|Operating heavy machinery controls|Assembly-line packaging|Watch repair|Locksmithing and key cutting|Small-engine servicing',
  'Hobbies and arts': 'Drawing and painting|Playing instruments|Instrument maintenance and setup|Model building|Brick-set building|Outdoor survival and camping|Calligraphy|Origami|Jigsaw puzzles',
  'Technology and computing': 'Using computers or devices|Camera, lighting and audio rig setup|Product demos|VR/AR interaction|3D printer setup and maintenance|Printer and copier servicing|Smartphone screen replacement|Laptop teardowns|Soldering and microsoldering|Console refurbishment|Network cabling',
  'Specialised professional': 'Barista workflows|Tea bar workflows|Chef and knife work|Sushi preparation|Lab protocols|Professional floristry',
};

const excludedCountries = {
  'AT',
  'BE',
  'BG',
  'HR',
  'CY',
  'CZ',
  'DK',
  'EE',
  'FI',
  'FR',
  'DE',
  'GR',
  'HU',
  'IE',
  'IT',
  'LV',
  'LT',
  'LU',
  'MT',
  'NL',
  'PL',
  'PT',
  'RO',
  'SK',
  'SI',
  'ES',
  'SE',
  'IS',
  'LI',
  'NO',
  'GB',
  'CH',
  'AU',
  'KR',
  'TW',
  'CN',
  'HK',
  'MO',
};
const canadaRegions = [
  'Alberta',
  'British Columbia',
  'Manitoba',
  'New Brunswick',
  'Newfoundland and Labrador',
  'Northwest Territories',
  'Nova Scotia',
  'Nunavut',
  'Ontario',
  'Prince Edward Island',
  'Quebec',
  'Saskatchewan',
  'Yukon',
];

class TaskForm extends StatefulWidget {
  const TaskForm({
    super.key,
    this.initial = const {},
    this.submitLabel = "Simpan metadata",
  });
  final Map<String, dynamic> initial;
  final String submitLabel;
  @override
  State<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<TaskForm> {
  final form = GlobalKey<FormState>();
  late String? category = widget.initial['category'],
      task = widget.initial['task_name'],
      country = widget.initial['country_code'],
      region = widget.initial['region'];
  late final workplace = TextEditingController(
    text: widget.initial['workplace_type'],
  );
  late final role = TextEditingController(
    text: widget.initial['recorder_role'],
  );
  static const Map<String, String> _fallbackCountries = {
    'ID': 'Indonesia',
    'MY': 'Malaysia',
    'SG': 'Singapore',
    'PH': 'Philippines',
    'TH': 'Thailand',
    'VN': 'Vietnam',
    'IN': 'India',
    'AU': 'Australia',
    'JP': 'Japan',
    'KR': 'South Korea',
    'GB': 'United Kingdom',
    'US': 'United States',
    'CA': 'Canada',
    'DE': 'Germany',
    'FR': 'France',
    'NL': 'Netherlands',
  };

  late final countries = kIsWeb
      ? Future<Map<String, String>?>.value(_fallbackCountries)
      : const MethodChannel('kamerakita.ai/camera_sensor')
            .invokeMapMethod<String, String>('countries')
            .then((v) => (v != null && v.isNotEmpty) ? v : _fallbackCountries)
            .catchError((Object _) => _fallbackCountries);
  @override
  void dispose() {
    workplace.dispose();
    role.dispose();
    super.dispose();
  }

  Widget choice(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> change, {
    String? Function(String?)? validate,
  }) => DropdownButtonFormField<String>(
    key: ValueKey('$label-${options.keys.firstOrNull}'),
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final e in options.entries)
        DropdownMenuItem(
          value: e.key,
          child: Text(e.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: change,
    validator: (v) => v == null ? 'Pilih $label' : validate?.call(v),
  );
  Map<String, String> options(Iterable<String> items) => {
    for (final s in items) s: s,
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Persiapan tugas')),
    body: FutureBuilder(
      future: countries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Daftar negara gagal dimuat. Buka kembali formulir.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final names = snapshot.data!;
        return Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.submitLabel == 'Lanjut ke SOP') ...[
                const CaptureProgress(step: 1),
                const SizedBox(height: 18),
                Text(
                  'Detail tugas',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 14),
              ],
              choice(
                'Kategori',
                category,
                options(activities.keys),
                (v) => setState(() {
                  category = v;
                  task = null;
                }),
              ),
              const SizedBox(height: 12),
              if (category != null)
                choice(
                  'Aktivitas',
                  task,
                  options(activities[category]!.split('|')),
                  (v) => setState(() => task = v),
                ),
              const SizedBox(height: 12),
              choice(
                'Negara perekaman',
                country,
                names,
                (v) => setState(() {
                  country = v;
                  region = null;
                }),
                validate: (v) => excludedCountries.contains(v)
                    ? 'Lokasi ini dikecualikan oleh brief.'
                    : null,
              ),
              if (country == 'CA')
                choice(
                  'Provinsi atau teritori',
                  region,
                  options(canadaRegions),
                  (v) => setState(() => region = v),
                  validate: (v) =>
                      v == 'Quebec' ? 'Quebec dikecualikan oleh brief.' : null,
                ),
              const SizedBox(height: 12),
              for (final item in [
                (workplace, 'Jenis tempat kerja'),
                (role, 'Profesi atau peran perekam'),
              ])
                TextFormField(
                  controller: item.$1,
                  decoration: InputDecoration(labelText: item.$2),
                  maxLength: 120,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
                ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(context, <String, dynamic>{
                      ...widget.initial,
                      'task_name': task,
                      'category': category,
                      'country': names[country],
                      'country_code': country,
                      'region': region ?? '',
                      'workplace_type': workplace.text.trim(),
                      'recorder_role': role.text.trim(),
                      'narrated': false,
                    });
                  }
                },
                child: Text(widget.submitLabel),
              ),
            ],
          ),
        );
      },
    ),
  );
}
