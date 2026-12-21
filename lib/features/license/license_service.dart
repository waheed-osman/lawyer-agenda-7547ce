import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'license_keys.dart';

enum LicenseKind { trial, expired, licensed }

class LicenseState {
  final LicenseKind kind;
  final int daysLeft; // -1 = بلا نهاية
  final String office;
  final int maxDevices;
  const LicenseState(this.kind, {this.daysLeft = 0, this.office = '', this.maxDevices = 10});
}

class _Lic {
  final String office;
  final int devices;
  final int expiry; // رقم اليوم (UTC) أو 0 = بلا نهاية
  _Lic(this.office, this.devices, this.expiry);
}

/// التجربة (20 يومًا) والترخيص بكود موقّع (Ed25519) يتحقق منه التطبيق دون إنترنت.
/// ملاحظة: أي حماية بلا خادم يمكن الالتفاف عليها بمسح بيانات التطبيق؛ هذه حماية معقولة لا مطلقة.
class AppLicense {
  AppLicense._();
  static final AppLicense i = AppLicense._();

  static const trialDays = 20;
  static const _kStart = 'app_t0';
  static const _kStart2 = 'sys_cfg_v';
  static const _kSeen = 'app_seen';
  static const _kCode = 'lic_code';

  final ValueNotifier<LicenseState> state =
      ValueNotifier(const LicenseState(LicenseKind.trial, daysLeft: trialDays));

  /// الإنفاذ مفعّل فقط بعد ضبط المفتاح العام؛ قبل ذلك لا يُقفل التطبيق.
  bool get enforced => kLicensePublicKey.isNotEmpty;
  bool get blocked => enforced && state.value.kind == LicenseKind.expired;

  /// أقصى عدد أجهزة للمزامنة بحسب الترخيص الحالي (0 = غير مسموح).
  int get maxDevices {
    final s = state.value;
    if (!enforced) return 10;
    if (s.kind == LicenseKind.expired) return 0;
    return s.maxDevices;
  }

  SharedPreferences? _sp;
  String _code = '';
  int _start = -1;
  int _now = 0;

  static int _today() => DateTime.now().toUtc().millisecondsSinceEpoch ~/ 86400000;

  /// رقم اليوم (UTC) لتاريخ محلي، لاستخدامه في أداة إصدار الأكواد والاختبار.
  static int dayOf(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

  Future<void> init() async {
    _now = _today();
    try {
      final sp = _sp = await SharedPreferences.getInstance();
      // حماية بسيطة من إرجاع ساعة الجهاز للخلف: نعتمد أكبر يوم سبق رؤيته
      final seen = sp.getInt(_kSeen) ?? 0;
      if (seen > _now) _now = seen;
      await sp.setInt(_kSeen, _now);
      final a = sp.getInt(_kStart);
      final b = sp.getInt(_kStart2);
      final start = (a != null && b != null) ? (a < b ? a : b) : (a ?? b ?? _now);
      await sp.setInt(_kStart, start);
      await sp.setInt(_kStart2, start);
      _start = start;
      _code = sp.getString(_kCode) ?? '';
    } catch (_) {}
    if (_start < 0) _start = _now;
    await _refresh();
  }

  /// يُستدعى عند عودة التطبيق للواجهة لإعادة حساب الحالة.
  Future<void> refresh() async {
    final t = _today();
    if (t > _now) {
      _now = t;
      try {
        await _sp?.setInt(_kSeen, _now);
      } catch (_) {}
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    if (_code.isNotEmpty) {
      final v = await _verify(_code);
      if (v != null) {
        if (v.expiry > 0 && _now > v.expiry) {
          state.value = LicenseState(LicenseKind.expired, office: v.office, maxDevices: v.devices);
          return;
        }
        state.value = LicenseState(
          LicenseKind.licensed,
          daysLeft: v.expiry > 0 ? v.expiry - _now : -1,
          office: v.office,
          maxDevices: v.devices,
        );
        return;
      }
    }
    final left = trialDays - (_now - _start);
    state.value = left > 0
        ? LicenseState(LicenseKind.trial, daysLeft: left)
        : const LicenseState(LicenseKind.expired);
  }

  Future<_Lic?> _verify(String code) async {
    try {
      if (kLicensePublicKey.isEmpty) return null;
      final parts = code.split('.');
      if (parts.length != 3 || parts[0] != 'LA1') return null;
      final msg = utf8.encode(parts[1]);
      final sig = base64Url.decode(base64Url.normalize(parts[2]));
      final pk = SimplePublicKey(base64.decode(kLicensePublicKey), type: KeyPairType.ed25519);
      final ok = await Ed25519().verify(msg, signature: Signature(sig, publicKey: pk));
      if (!ok) return null;
      final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      if (j is! Map) return null;
      var d = j['d'] is int ? j['d'] as int : 1;
      if (d < 1) d = 1;
      if (d > 10) d = 10;
      final e = j['e'] is int ? j['e'] as int : 0;
      return _Lic((j['o'] ?? '').toString(), d, e);
    } catch (_) {
      return null;
    }
  }

  /// يعيد null عند النجاح أو رسالة الخطأ.
  Future<String?> activate(String raw) async {
    if (!enforced) return 'التفعيل غير مهيّأ في هذه النسخة بعد';
    final code = raw.replaceAll(RegExp(r'\s'), '');
    final v = await _verify(code);
    if (v == null) return 'كود غير صالح. تأكد من نسخه كاملًا بدون تعديل';
    if (v.expiry > 0 && _now > v.expiry) return 'هذا الكود منتهي الصلاحية';
    _code = code;
    try {
      await _sp?.setString(_kCode, code);
    } catch (_) {}
    await _refresh();
    return null;
  }
}
