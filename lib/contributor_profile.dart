import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'capture_theme.dart';
import 'task_metadata.dart';

const _secureChannel = MethodChannel('kamerakita.ai/camera_sensor');

class ContributorProfile {
  const ContributorProfile({
    this.countryCode = '',
    this.countryName = '',
    this.region = '',
    this.workplaceType = '',
    this.recorderRole = '',
    this.skipSop = false,
  });

  const ContributorProfile.empty()
      : countryCode = '',
        countryName = '',
        region = '',
        workplaceType = '',
        recorderRole = '',
        skipSop = false;

  final String countryCode;
  final String countryName;
  final String region;
  final String workplaceType;
  final String recorderRole;
  final bool skipSop;

  bool get isLocationValid =>
      countryCode.isNotEmpty &&
      !excludedCountries.contains(countryCode) &&
      !(countryCode == 'CA' && region == 'Quebec') &&
      (countryCode != 'CA' || region.isNotEmpty);

  bool get isComplete =>
      isLocationValid &&
      countryName.isNotEmpty &&
      workplaceType.trim().isNotEmpty &&
      recorderRole.trim().isNotEmpty;

  String get summaryLabel {
    if (!isComplete) return 'Lengkapi lokasi & profil kerja';
    final area = region.isNotEmpty ? '$countryName ($region)' : countryName;
    return '$area · $workplaceType · $recorderRole';
  }

  Map<String, dynamic> toJson() => {
        'country_code': countryCode,
        'country': countryName,
        'region': region,
        'workplace_type': workplaceType,
        'recorder_role': recorderRole,
        'skip_sop': skipSop,
      };

  factory ContributorProfile.fromJson(Map<String, dynamic> json) {
    return ContributorProfile(
      countryCode: (json['country_code'] ?? '').toString(),
      countryName: (json['country'] ?? json['country_name'] ?? '').toString(),
      region: (json['region'] ?? '').toString(),
      workplaceType: (json['workplace_type'] ?? '').toString(),
      recorderRole: (json['recorder_role'] ?? '').toString(),
      skipSop: json['skip_sop'] == true,
    );
  }

  ContributorProfile copyWith({
    String? countryCode,
    String? countryName,
    String? region,
    String? workplaceType,
    String? recorderRole,
    bool? skipSop,
  }) {
    return ContributorProfile(
      countryCode: countryCode ?? this.countryCode,
      countryName: countryName ?? this.countryName,
      region: region ?? this.region,
      workplaceType: workplaceType ?? this.workplaceType,
      recorderRole: recorderRole ?? this.recorderRole,
      skipSop: skipSop ?? this.skipSop,
    );
  }
}

class ContributorProfileRepository {
  static const _storageKey = 'contributor_profile';
  static final ValueNotifier<ContributorProfile> notifier =
      ValueNotifier<ContributorProfile>(const ContributorProfile.empty());

  static Future<void> load() async {
    if (kIsWeb) return;
    try {
      final raw = await _secureChannel.invokeMethod<String>('readSecureData', {
        'key': _storageKey,
      });
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          notifier.value = ContributorProfile.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      }
    } catch (_) {
      // Offline, test, or uninitialized secure storage.
    }
  }

  static Future<void> save(
    ContributorProfile profile, {
    Dio? client,
  }) async {
    notifier.value = profile;
    if (!kIsWeb) {
      try {
        await _secureChannel.invokeMethod<bool>('saveSecureData', {
          'key': _storageKey,
          'value': jsonEncode(profile.toJson()),
        });
      } catch (_) {
        // Ignore in widget tests without native handler.
      }
    }

    if ((ApiClient.instance.isAuthenticated || client != null) && !kIsWeb) {
      try {
        final dio = client ?? ApiClient.instance.dio;
        await dio.patch<dynamic>(
          '/mobile/me',
          data: {
            'country_code': profile.countryCode,
            'country': profile.countryName,
            'region': profile.region,
            'workplace_type': profile.workplaceType,
            'recorder_role': profile.recorderRole,
          },
        );
      } catch (_) {
        // Best-effort remote sync; local encrypted copy is source of truth offline.
      }
    }
  }
}

Future<ContributorProfile?> showContributorProfileSheet(
  BuildContext context, {
  ContributorProfile? initial,
  String title = 'Profil Kerja & Lokasi',
  String submitLabel = 'Simpan & Lanjutkan',
}) {
  return Navigator.push<ContributorProfile>(
    context,
    MaterialPageRoute(
      builder: (_) => ContributorProfileScreen(
        initial: initial ?? ContributorProfileRepository.notifier.value,
        title: title,
        submitLabel: submitLabel,
      ),
    ),
  );
}

class ContributorProfileScreen extends StatefulWidget {
  const ContributorProfileScreen({
    super.key,
    required this.initial,
    this.title = 'Profil Kerja & Lokasi',
    this.submitLabel = 'Simpan & Lanjutkan',
  });

  final ContributorProfile initial;
  final String title;
  final String submitLabel;

  @override
  State<ContributorProfileScreen> createState() =>
      _ContributorProfileScreenState();
}

class _ContributorProfileScreenState extends State<ContributorProfileScreen> {
  final _form = GlobalKey<FormState>();
  late String? _country =
      widget.initial.countryCode.isEmpty ? null : widget.initial.countryCode;
  late String? _region =
      widget.initial.region.isEmpty ? null : widget.initial.region;
  late final _workplace = TextEditingController(
    text: widget.initial.workplaceType,
  );
  late final _role = TextEditingController(
    text: widget.initial.recorderRole,
  );
  bool _saving = false;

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

  late final Future<Map<String, String>?> _countries = kIsWeb
      ? Future<Map<String, String>?>.value(_fallbackCountries)
      : const MethodChannel('kamerakita.ai/camera_sensor')
            .invokeMapMethod<String, String>('countries')
            .then((v) => (v != null && v.isNotEmpty) ? v : _fallbackCountries)
            .catchError((Object _) => _fallbackCountries);

  @override
  void dispose() {
    _workplace.dispose();
    _role.dispose();
    super.dispose();
  }

  Future<void> _submit(Map<String, String> names) async {
    if (!_form.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    final next = widget.initial.copyWith(
      countryCode: _country,
      countryName: names[_country] ?? '',
      region: _country == 'CA' ? (_region ?? '') : '',
      workplaceType: _workplace.text.trim(),
      recorderRole: _role.text.trim(),
    );
    await ContributorProfileRepository.save(next);
    if (mounted) Navigator.pop(context, next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: FutureBuilder<Map<String, String>?>(
        future: _countries,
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
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: brandSky,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: brandBlue),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Cukup diisi sekali. Data ini otomatis dipakai di semua rekaman Anda.',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: brandInk,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: names.containsKey(_country) ? _country : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Negara perekaman',
                      ),
                      items: [
                        for (final e in names.entries)
                          DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _country = v;
                        _region = null;
                      }),
                      validator: (v) {
                        if (v == null) return 'Pilih Negara perekaman';
                        if (excludedCountries.contains(v)) {
                          return 'Lokasi ini dikecualikan oleh brief.';
                        }
                        return null;
                      },
                    ),
                    if (_country == 'CA') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue:
                            canadaRegions.contains(_region) ? _region : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Provinsi atau teritori',
                        ),
                        items: [
                          for (final r in canadaRegions)
                            DropdownMenuItem(value: r, child: Text(r)),
                        ],
                        onChanged: (v) => setState(() => _region = v),
                        validator: (v) {
                          if (v == null) return 'Pilih Provinsi atau teritori';
                          if (v == 'Quebec') {
                            return 'Quebec dikecualikan oleh brief.';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _workplace,
                      decoration: const InputDecoration(
                        labelText: 'Jenis tempat kerja',
                        hintText: 'Contoh: Bengkel, Workshop kayu, Dapur',
                      ),
                      maxLength: 120,
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _role,
                      decoration: const InputDecoration(
                        labelText: 'Profesi atau peran perekam',
                        hintText: 'Contoh: Mekanik, Tukang kayu, Barista',
                      ),
                      maxLength: 120,
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Wajib diisi' : null,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _saving ? null : () => _submit(names),
                      child: Text(_saving ? 'Menyimpan…' : widget.submitLabel),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
