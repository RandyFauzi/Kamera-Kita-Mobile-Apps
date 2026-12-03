import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'api_client.dart';
import 'capture_theme.dart';
import 'contributor_profile.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _otpSent = false;
  bool _requiresName = false;
  bool _usePasswordMode = false;
  bool _busy = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;
  String? _error;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startResendCountdown([int seconds = 60]) {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendSeconds <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  String _formatDioError(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
      return e.message ?? 'Koneksi ke server gagal.';
    }
    return e.toString();
  }

  Future<void> _sendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Masukkan alamat email yang valid.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ApiClient.instance.requestEmailOtp(email);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _requiresName = res['requires_name'] == true;
      });
      _startResendCountdown((res['resend_after'] as num?)?.toInt() ?? 60);
    } catch (e) {
      if (mounted) setState(() => _error = _formatDioError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Masukkan kode OTP dari email Anda.');
      return;
    }
    if (_requiresName && _nameController.text.trim().isEmpty) {
      setState(() => _error = 'Masukkan nama lengkap untuk mendaftar.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await ApiClient.instance.verifyEmailOtp(
        _emailController.text,
        code,
        name: _requiresName ? _nameController.text : null,
      );
      await _finishAuth(user);
    } catch (e) {
      if (mounted) setState(() => _error = _formatDioError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loginWithPassword() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Email dan kata sandi wajib diisi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await ApiClient.instance.login(email, password);
      await _finishAuth(user);
    } catch (e) {
      if (mounted) setState(() => _error = _formatDioError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finishAuth(Map<String, dynamic>? user) async {
    if (user != null) {
      final current = ContributorProfileRepository.notifier.value;
      final merged = current.copyWith(
        countryCode: (user['country_code'] as String?)?.isNotEmpty == true
            ? user['country_code'] as String
            : null,
        countryName: (user['country'] as String?)?.isNotEmpty == true
            ? user['country'] as String
            : null,
        region: user['region'] as String?,
        workplaceType: (user['workplace_type'] as String?)?.isNotEmpty == true
            ? user['workplace_type'] as String
            : null,
        recorderRole: (user['recorder_role'] as String?)?.isNotEmpty == true
            ? user['recorder_role'] as String
            : null,
      );
      if (merged.isComplete && !current.isComplete) {
        await ContributorProfileRepository.save(merged);
      }
    }
    if (!mounted) return;
    if (!ContributorProfileRepository.notifier.value.isComplete) {
      await showContributorProfileSheet(
        context,
        title: 'Lengkapi Profil Kerja',
        submitLabel: 'Simpan & Masuk',
      );
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const KameraKitaBrandTitle(section: 'Akun')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                _usePasswordMode
                    ? 'Masuk dengan kata sandi'
                    : _otpSent
                        ? 'Verifikasi kode OTP'
                        : 'Masuk atau daftar',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                _usePasswordMode
                    ? 'Gunakan email dan kata sandi akun KameraKita Anda.'
                    : _otpSent
                        ? 'Masukkan 6 digit kode yang kami kirim ke ${_emailController.text.trim()}.'
                        : 'Masukkan email Anda. Kami akan mengirimkan kode OTP sekali pakai tanpa perlu kata sandi.',
                style: const TextStyle(color: brandMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                controller: _emailController,
                enabled: !_busy && !_otpSent,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'nama@email.com',
                ),
              ),
              if (_usePasswordMode) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Kata sandi'),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _busy ? null : _loginWithPassword,
                  child: Text(_busy ? 'Memproses…' : 'Masuk'),
                ),
              ] else if (_otpSent) ...[
                if (_requiresName) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap',
                      hintText: 'Sesuai identitas Anda',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _otpController,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'Kode OTP (6 digit)',
                    hintText: '123456',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy ? null : _verifyOtp,
                  child: Text(_busy ? 'Memverifikasi…' : 'Verifikasi & Masuk'),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _otpSent = false;
                              _otpController.clear();
                              _error = null;
                            }),
                      child: const Text('Ganti email'),
                    ),
                    TextButton(
                      onPressed:
                          (_busy || _resendSeconds > 0) ? null : _sendOtp,
                      child: Text(
                        _resendSeconds > 0
                            ? 'Kirim ulang (${_resendSeconds}d)'
                            : 'Kirim ulang OTP',
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _busy ? null : _sendOtp,
                  child: Text(_busy ? 'Mengirim OTP…' : 'Kirim Kode OTP'),
                ),
              ],
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _usePasswordMode = !_usePasswordMode;
                        _otpSent = false;
                        _error = null;
                      }),
                child: Text(
                  _usePasswordMode
                      ? 'Masuk / daftar pakai Email OTP'
                      : 'Masuk dengan kata sandi',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
