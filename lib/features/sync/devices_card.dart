import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../license/license_service.dart';
import 'sync_service.dart';

/// بطاقة الأجهزة المتزامنة: المسؤول يضبط العدد (1-10) ويحذف الأجهزة.
class DevicesCard extends StatefulWidget {
  const DevicesCard({super.key});
  @override
  State<DevicesCard> createState() => _DevicesCardState();
}

class _DevicesCardState extends State<DevicesCard> {
  final _s = SyncService.i;
  DeviceRegistry? _reg;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await _s.loadRegistry();
      if (!mounted) return;
      setState(() => _reg = r);
    } catch (e) {
      if (!mounted) return;
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
      final r = await _s.loadRegistry();
      if (!mounted) return;
      setState(() {
        _reg = r;
        _err = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reg = _reg;
    final cap = AppLicense.i.maxDevices;
    final top = cap < 1 ? 1 : (cap > 10 ? 10 : cap);
    final isAdmin = reg != null && (reg.admin.isEmpty || reg.admin == _s.deviceId);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(
                child: Text('الأجهزة المتزامنة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              if (_busy)
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              else
                IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'تحديث'),
            ]),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(_err!, style: const TextStyle(color: Colors.red)),
              ),
            if (reg != null) ...[
              Row(children: [
                const Text('الحد الأقصى للأجهزة: '),
                if (isAdmin)
                  DropdownButton<int>(
                    value: reg.limit > top ? top : reg.limit,
                    items: [
                      for (var i = 1; i <= top; i++) DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: _busy ? null : (v) => v == null ? null : _run(() => _s.setDeviceLimit(v)),
                  )
                else
                  Text('${reg.limit}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('  (الترخيص يسمح بحد أقصى $top)', style: const TextStyle(fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text('المسجّل: ${reg.devices.length} من ${reg.limit}'),
              const Divider(),
              for (final d in reg.devices)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(d['id'] == reg.admin ? Icons.admin_panel_settings : Icons.devices),
                  title: Text(
                    '${d['name'] ?? 'جهاز'}${d['id'] == _s.deviceId ? ' (هذا الجهاز)' : ''}${d['id'] == reg.admin ? ' - المسؤول' : ''}',
                  ),
                  trailing: isAdmin
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final ok = await confirm(context, 'حذف الجهاز من المزامنة؟', ok: 'حذف');
                                  if (ok) await _run(() => _s.removeDevice(d['id'].toString()));
                                },
                        )
                      : null,
                ),
              if (!isAdmin)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final ok = await confirm(
                                context, 'هتبقى إدارة الأجهزة من هذا الجهاز بدل الجهاز المسؤول الحالي. متأكد؟',
                                ok: 'استلام الإدارة');
                            if (ok) await _run(() => _s.claimAdmin());
                          },
                    child: const Text('استلام الإدارة لهذا الجهاز'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
