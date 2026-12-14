import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'api_client.dart';
import 'capture_theme.dart';
import 'contributor_profile.dart';
import 'legal_privacy.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.initialUsePasswordMode = false});

  final bool initialUsePasswordMode;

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
  late bool _usePasswordMode = widget.initialUsePasswordMode;
  bool _obscurePassword = true;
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
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 235 + topPadding,
                  child: Image.asset(
                    'assets/figma/login_header_clouds.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
                if (Navigator.canPop(context))
                  Positioned(
                    top: topPadding + 8,
                    left: 12,
                    child: CircleAvatar(
                      backgroundColor: Colors.white.withValues(alpha: 0.85),
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: brandInk,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                Column(
                  children: [
                    SizedBox(height: topPadding + 78),
                    Center(
                      child: Image.asset(
                        'assets/figma/login_mascot_peek.png',
                        height: 112,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x140F172A),
                            blurRadius: 24,
                            offset: Offset(0, -6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: Image.asset(
                                        'assets/kamerakita-mark.png',
                                        width: 28,
                                        height: 28,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'KameraKita ',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: brandInk,
                                      ),
                                    ),
                                    const Text(
                                      'AI',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: brandBlue,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _usePasswordMode
                                      ? 'Masuk ke KameraKita'
                                      : _otpSent
                                          ? 'Verifikasi Kode OTP'
                                          : 'Masuk atau Daftar',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _usePasswordMode
                                      ? 'Dan mulai berkontribusi bersama kami!'
                                      : _otpSent
                                          ? 'Masukkan 6 digit kode yang dikirim ke ${_emailController.text.trim()}.'
                                          : 'Masukkan email Anda untuk menerima kode OTP sekali pakai.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: brandMuted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (_error != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF2F2),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFFECACA),
                                      ),
                                    ),
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(
                                        color: Color(0xFFB91C1C),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                const Text(
                                  'Alamat Email',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: brandInk,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: _emailController,
                                  enabled: !_busy && !_otpSent,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    hintText: 'name@mail.com',
                                    isDense: true,
                                  ),
                                ),
                                if (_usePasswordMode) ...[
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Kata Sandi',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _passwordController,
                                    enabled: !_busy,
                                    obscureText: _obscurePassword,
                                    decoration: InputDecoration(
                                      hintText: '********',
                                      isDense: true,
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                          size: 18,
                                          color: brandMuted,
                                        ),
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    height: 46,
                                    child: FilledButton(
                                      onPressed:
                                          _busy ? null : _loginWithPassword,
                                      style: FilledButton.styleFrom(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      child: Text(
                                        _busy ? 'Memproses…' : 'Masuk',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ] else if (_otpSent) ...[
                                  if (_requiresName) ...[
                                    const SizedBox(height: 14),
                                    const Text(
                                      'Nama Lengkap',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: brandInk,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: _nameController,
                                      enabled: !_busy,
                                      decoration: const InputDecoration(
                                        hintText: 'Sesuai identitas Anda',
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Kode OTP (6 digit)',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _otpController,
                                    enabled: !_busy,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    decoration: const InputDecoration(
                                      hintText: '123456',
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 46,
                                    child: FilledButton(
                                      onPressed: _busy ? null : _verifyOtp,
                                      style: FilledButton.styleFrom(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      child: Text(
                                        _busy
                                            ? 'Memverifikasi…'
                                            : 'Verifikasi & Masuk',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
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
                                            (_busy || _resendSeconds > 0)
                                                ? null
                                                : _sendOtp,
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
                                  SizedBox(
                                    height: 46,
                                    child: FilledButton(
                                      onPressed: _busy ? null : _sendOtp,
                                      style: FilledButton.styleFrom(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                      child: Text(
                                        _busy
                                            ? 'Mengirim OTP…'
                                            : 'Kirim Kode OTP',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Divider(
                                        color: brandLine.withValues(alpha: 0.9),
                                      ),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Text(
                                        'atau',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: brandMuted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        color: brandLine.withValues(alpha: 0.9),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                          _usePasswordMode = !_usePasswordMode;
                                          _otpSent = false;
                                          _error = null;
                                        }),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    side: const BorderSide(color: brandLine),
                                  ),
                                  icon: Icon(
                                    _usePasswordMode
                                        ? Icons.mark_email_read_outlined
                                        : Icons.lock_outline_rounded,
                                    size: 18,
                                    color: brandBlue,
                                  ),
                                  label: Text(
                                    _usePasswordMode
                                        ? 'Masuk / Daftar pakai Email OTP'
                                        : 'Masuk dengan Kata Sandi',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: brandInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'Dengan mendaftar, Anda menyetujui ',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: brandMuted,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const TermsOfUseScreen(),
                                        ),
                                      ),
                                      child: const Text(
                                        'Syarat & Ketentuan',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: brandBlue,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      ' serta ',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: brandMuted,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const PrivacyChoicesScreen(),
                                        ),
                                      ),
                                      child: const Text(
                                        'Kebijakan Privasi',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: brandBlue,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      ' KameraKita.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: brandMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
