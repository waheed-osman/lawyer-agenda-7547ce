import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils.dart';
import '../../core/web_io.dart';
import '../../data/backup.dart';
import '../../services/security.dart';
import 'license_keys.dart';
import 'license_service.dart';

/// يغطي التطبيق بشاشة التفعيل عند انتهاء التجربة (إن كان الإنفاذ مفعّلًا).
class AppLicenseGate extends StatefulWidget {
  final Widget child;
  const AppLicenseGate({super.key, required this.child});
  @override
  State<AppLicenseGate> createState() => _AppLicenseGateState();
}

class _AppLicenseGateState extends State<AppLicenseGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) AppLicense.i.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LicenseState>(
      valueListenable: AppLicense.i.state,
      builder: (_, s, __) {
        final block = AppLicense.i.enforced && s.kind == LicenseKind.expired;
        return Stack(children: [
          widget.child,
          if (block)
            Positioned.fill(
              child: Overlay(initialEntries: [
                OverlayEntry(builder: (_) => const LicenseScreen(gated: true)),
              ]),
            ),
        ]);
      },
    );
  }
}

class LicenseScreen extends StatefulWidget {
  final bool gated;
  const LicenseScreen({super.key, this.gated = false});
  @override
  State<LicenseScreen> createState() => _LicenseScreenState();
}

class _LicenseScreenState extends State<LicenseScreen> {
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await AppLicense.i.activate(_code.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
    } else {
      _code.clear();
      toast(context, 'تم التفعيل بنجاح');
    }
  }

  Future<void> _backup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (kIsWeb) {
        final text = await Backup.exportJson();
        downloadBytes(Backup.fileName(), Uint8List.fromList(utf8.encode(text)), 'application/json');
      } else {
        final f = await Backup.export();
        await Security.guard(() => Share.shareXFiles([XFile(f.path)], subject: 'نسخة احتياطية - أجندة المحامي'));
      }
    } catch (e) {
      if (mounted) toast(context, 'تعذّر إنشاء النسخة: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  String _statusText(LicenseState s) {
    switch (s.kind) {
      case LicenseKind.trial:
        return 'نسخة تجريبية: باقي ${s.daysLeft} يوم من ${AppLicense.trialDays}';
      case LicenseKind.licensed:
        final exp = s.daysLeft < 0 ? 'بلا تاريخ انتهاء' : 'باقي ${s.daysLeft} يوم';
        return 'مفعّلة${s.office.isEmpty ? '' : ' للمكتب: ${s.office}'}\nأقصى عدد أجهزة للمزامنة: ${s.maxDevices}\n$exp';
      case LicenseKind.expired:
        return 'انتهت فترة التجربة أو الترخيص. أدخل كود التفعيل للمتابعة.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الترخيص والتفعيل'),
        automaticallyImplyLeading: !widget.gated,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ValueListenableBuilder<LicenseState>(
          valueListenable: AppLicense.i.state,
          builder: (_, s, __) {
            final bad = s.kind == LicenseKind.expired;
            return Card(
              color: bad ? Colors.red.withValues(alpha: 0.12) : Colors.green.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_statusText(s), style: const TextStyle(fontSize: 15, height: 1.6)),
              ),
            );
          },
        ),
        if (!AppLicense.i.enforced)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('التفعيل غير مهيّأ في هذه النسخة، والتطبيق لن يُقفل.',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _code,
          minLines: 2,
          maxLines: 5,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'كود التفعيل', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _activate,
          icon: const Icon(Icons.verified_user),
          label: const Text('تفعيل'),
        ),
        if (kLicenseContact.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('للحصول على كود التفعيل: $kLicenseContact', style: const TextStyle(height: 1.6)),
        ],
        if (widget.gated) ...[
          const SizedBox(height: 24),
          const Divider(),
          const Text('بياناتك محفوظة ولن تُمسح. يمكنك تصدير نسخة احتياطية منها الآن.',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _backup,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('تصدير نسخة احتياطية'),
          ),
        ],
      ]),
    );
  }
}
