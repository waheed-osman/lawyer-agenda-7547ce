import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/backup.dart';
import '../../data/db.dart';
import '../license/license_service.dart';

enum SyncResult { notConfigured, upToDate, pushed, pulled, conflict, error }

class SyncConfig {
  String owner, repo, token, passphrase;
  bool auto;
  SyncConfig({this.owner = '', this.repo = '', this.token = '', this.passphrase = '', this.auto = false});
  bool get ready => owner.isNotEmpty && repo.isNotEmpty && token.isNotEmpty && passphrase.isNotEmpty;
}

/// مزامنة مشفّرة بين الأجهزة (الويب والأندرويد) عبر مستودع GitHub خاص.
/// التشفير AES-256-GCM يتم على الجهاز بكلمة سر لا تغادره، فلا يرى GitHub إلا بيانات مشفرة.
class DeviceRegistry {
  final int limit;
  final String admin;
  final List<Map<String, dynamic>> devices;
  DeviceRegistry(this.limit, this.admin, this.devices);
}

class SyncService with WidgetsBindingObserver {
  SyncService._();
  static final SyncService i = SyncService._();

  static const _path = 'lawyer_agenda_sync.json';
  static const _branch = 'main';

  final cfg = SyncConfig();
  final ValueNotifier<String> status = ValueNotifier('غير مفعّلة');
  final ValueNotifier<DateTime?> lastSync = ValueNotifier(null);

  String _deviceId = '';
  String _lastSha = '';
  bool _dirty = false;
  bool _busy = false;
  bool _muteChanges = false;
  Timer? _debounce;
  Timer? _poll;
  bool _fg = true; // التطبيق ظاهر أمام المستخدم؟ (لا مزامنة تلقائية في الخلفية)
  List<int>? _sessionSalt;
  final _aes = AesGcm.with256bits();
  final _keyCache = <String, SecretKey>{};

  SharedPreferences? _sp;

  Future<void> init() async {
    try {
      final sp = _sp = await SharedPreferences.getInstance();
      cfg
        ..owner = sp.getString('sync_owner') ?? ''
        ..repo = sp.getString('sync_repo') ?? ''
        ..token = sp.getString('sync_token') ?? ''
        ..passphrase = sp.getString('sync_pass') ?? ''
        ..auto = sp.getBool('sync_auto') ?? false;
      _lastSha = sp.getString('sync_sha') ?? '';
      _dirty = sp.getBool('sync_dirty') ?? false;
      var id = sp.getString('sync_device');
      if (id == null || id.isEmpty) {
        id = List.generate(8, (_) => Random.secure().nextInt(16).toRadixString(16)).join();
        await sp.setString('sync_device', id);
      }
      _deviceId = id;
      final ls = sp.getInt('sync_last');
      if (ls != null) lastSync.value = DateTime.fromMillisecondsSinceEpoch(ls);
    } catch (_) {}
    status.value = cfg.ready ? 'جاهزة' : 'غير مفعّلة';
    Db.i.addListener(_onDbChanged);
    WidgetsBinding.instance.addObserver(this);
    if (cfg.ready && cfg.auto) unawaited(syncNow());
    // فحص دوري كل دقيقتين لالتقاط تغييرات الجهاز الآخر دون إعادة فتح التطبيق
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(minutes: 2), (_) {
      if (_fg && cfg.ready && cfg.auto) unawaited(syncNow());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _fg = s == AppLifecycleState.resumed;
    if (s == AppLifecycleState.resumed && cfg.ready && cfg.auto) unawaited(syncNow());
  }

  void _onDbChanged() {
    if (_muteChanges || !cfg.ready) return;
    _setDirty(true);
    if (cfg.auto) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 25), () {
        if (_fg) unawaited(syncNow());
      });
    }
  }

  Future<void> _setDirty(bool v) async {
    _dirty = v;
    try {
      await _sp?.setBool('sync_dirty', v);
    } catch (_) {}
  }

  Future<void> saveConfig() async {
    final sp = _sp ??= await SharedPreferences.getInstance();
    await sp.setString('sync_owner', cfg.owner);
    await sp.setString('sync_repo', cfg.repo);
    await sp.setString('sync_token', cfg.token);
    await sp.setString('sync_pass', cfg.passphrase);
    await sp.setBool('sync_auto', cfg.auto);
    _registered = false;
    status.value = cfg.ready ? 'جاهزة' : 'غير مفعّلة';
  }

  Future<void> disconnect() async {
    cfg
      ..owner = ''
      ..repo = ''
      ..token = ''
      ..passphrase = ''
      ..auto = false;
    _lastSha = '';
    _dirty = false;
    _registered = false;
    final sp = _sp ??= await SharedPreferences.getInstance();
    for (final k in ['sync_owner', 'sync_repo', 'sync_token', 'sync_pass', 'sync_sha', 'sync_dirty', 'sync_last']) {
      await sp.remove(k);
    }
    await sp.setBool('sync_auto', false);
    lastSync.value = null;
    status.value = 'غير مفعّلة';
  }

  // ---------- GitHub ----------
  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${cfg.token}',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
      };

  Uri get _url => Uri.https('api.github.com', '/repos/${cfg.owner}/${cfg.repo}/contents/$_path', {'ref': _branch});

  /// يعيد sha للملف أو null إن لم يوجد بعد. يرمي استثناء برسالة عربية عند الخطأ.
  Future<String?> _remoteSha() async {
    final r = await http.get(_url, headers: _headers).timeout(const Duration(seconds: 40));
    if (r.statusCode == 404) {
      // 404 قد يعني مستودعًا غير موجود أو توكن غير صالح؛ نتحقق من المستودع.
      final rr = await http
          .get(Uri.https('api.github.com', '/repos/${cfg.owner}/${cfg.repo}'), headers: _headers)
          .timeout(const Duration(seconds: 40));
      if (rr.statusCode == 404) throw 'المستودع غير موجود أو التوكن لا يملك صلاحية عليه';
      if (rr.statusCode == 401) throw 'التوكن غير صالح';
      return null;
    }
    if (r.statusCode == 401) throw 'التوكن غير صالح أو منتهي';
    if (r.statusCode == 403) throw 'ممنوع: راجع صلاحيات التوكن (Contents: Read and write)';
    if (r.statusCode != 200) throw 'خطأ من GitHub (${r.statusCode})';
    final j = jsonDecode(r.body);
    return (j is Map ? j['sha'] : null)?.toString();
  }

  /// يتحقق أن النص هو غلاف التشفير الخاص بنا (وليس ردّ بيانات GitHub الوصفي).
  bool _isEnvelope(String t) {
    try {
      final j = jsonDecode(t);
      return j is Map && j['salt'] is String && j['data'] is String;
    } catch (_) {
      return false;
    }
  }

  /// يستخرج النص من ردّ GitHub الوصفي (content بصيغة base64) إن لم يُرجع المتصفح النص الخام.
  String? _fromMeta(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['content'] is String && (j['content'] as String).trim().isNotEmpty) {
        return utf8.decode(base64Decode((j['content'] as String).replaceAll(RegExp(r'\s'), '')));
      }
    } catch (_) {}
    return null;
  }

  Future<String> _remoteRaw(String sha) async {
    final r = await http
        .get(_url, headers: {..._headers, 'Accept': 'application/vnd.github.raw+json'})
        .timeout(const Duration(minutes: 3));
    if (r.statusCode != 200) throw 'تعذّر تنزيل البيانات (${r.statusCode})';
    final text = utf8.decode(r.bodyBytes);
    if (_isEnvelope(text)) return text;
    // المتصفح قد يتجاهل Accept: نجرّب base64 من الردّ الوصفي
    final m = _fromMeta(text);
    if (m != null && _isEnvelope(m)) return m;
    // الملفات الكبيرة (>1MB): نستخدم Git blobs API
    final b = await http
        .get(Uri.https('api.github.com', '/repos/${cfg.owner}/${cfg.repo}/git/blobs/$sha'), headers: _headers)
        .timeout(const Duration(minutes: 3));
    if (b.statusCode == 200) {
      final m2 = _fromMeta(b.body);
      if (m2 != null && _isEnvelope(m2)) return m2;
    }
    throw 'تعذّر قراءة ملف المزامنة من السحابة (صيغة غير متوقعة)';
  }

  Future<String> _putRemote(String text, String? sha) async {
    final body = jsonEncode({
      'message': 'sync ${DateTime.now().toIso8601String()}',
      'content': base64Encode(utf8.encode(text)),
      'branch': _branch,
      if (sha != null) 'sha': sha,
    });
    final r = await http
        .put(_url, headers: {..._headers, 'Content-Type': 'application/json'}, body: body)
        .timeout(const Duration(minutes: 3));
    if (r.statusCode == 409 || r.statusCode == 422) throw 'تعارض: تغيّرت البيانات على جهاز آخر، أعد المزامنة';
    if (r.statusCode == 401 || r.statusCode == 403) throw 'لا توجد صلاحية كتابة: راجع التوكن';
    if (r.statusCode != 200 && r.statusCode != 201) throw 'تعذّر الرفع (${r.statusCode})';
    final j = jsonDecode(r.body);
    return (j['content']?['sha'] ?? '').toString();
  }

  // ---------- سجل الأجهزة المتزامنة (يضبطه المسؤول) ----------
  static const _devPath = 'lawyer_agenda_devices.json';
  bool _registered = false;

  Uri get _devUrl =>
      Uri.https('api.github.com', '/repos/${cfg.owner}/${cfg.repo}/contents/$_devPath', {'ref': _branch});

  String get deviceId => _deviceId;

  String _deviceName() {
    final p = kIsWeb ? 'ويب' : (defaultTargetPlatform == TargetPlatform.android ? 'أندرويد' : 'جهاز');
    final id = _deviceId.length >= 4 ? _deviceId.substring(0, 4) : _deviceId;
    return '$p $id';
  }

  Future<(Map<String, dynamic>, String?)> _readRegistry() async {
    final r = await http.get(_devUrl, headers: _headers).timeout(const Duration(seconds: 40));
    if (r.statusCode == 404) {
      return (<String, dynamic>{'limit': 10, 'admin': '', 'devices': <dynamic>[]}, null);
    }
    if (r.statusCode != 200) throw 'تعذّر قراءة سجل الأجهزة (${r.statusCode})';
    final j = jsonDecode(r.body);
    final sha = (j is Map ? j['sha'] : null)?.toString();
    final raw = (j is Map ? j['content'] : null)?.toString() ?? '';
    final text = utf8.decode(base64Decode(raw.replaceAll(RegExp(r'\s'), '')));
    final m = jsonDecode(text);
    final map = m is Map ? Map<String, dynamic>.from(m) : <String, dynamic>{};
    map['limit'] ??= 10;
    map['admin'] ??= '';
    map['devices'] ??= <dynamic>[];
    return (map, sha);
  }

  Future<void> _writeRegistry(Map<String, dynamic> m, String? sha) async {
    final body = jsonEncode({
      'message': 'devices',
      'content': base64Encode(utf8.encode(jsonEncode(m))),
      'branch': _branch,
      if (sha != null) 'sha': sha,
    });
    final r = await http
        .put(_devUrl, headers: {..._headers, 'Content-Type': 'application/json'}, body: body)
        .timeout(const Duration(seconds: 40));
    if (r.statusCode == 409 || r.statusCode == 422) throw 'تعارض في سجل الأجهزة، أعد المحاولة';
    if (r.statusCode == 401 || r.statusCode == 403) throw 'لا توجد صلاحية كتابة: راجع التوكن';
    if (r.statusCode != 200 && r.statusCode != 201) throw 'تعذّر تحديث سجل الأجهزة (${r.statusCode})';
  }

  List<Map<String, dynamic>> _devList(Map<String, dynamic> m) {
    final raw = m['devices'];
    final out = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) out.add(Map<String, dynamic>.from(e));
      }
    }
    return out;
  }

  int _limitOf(Map<String, dynamic> m) {
    final v = m['limit'];
    final n = v is int ? v : 10;
    return n < 1 ? 1 : (n > 10 ? 10 : n);
  }

  /// يسجّل هذا الجهاز في السحابة، ويرفض إن بلغ عدد الأجهزة الحد الذي ضبطه المسؤول.
  Future<void> _ensureRegistered() async {
    if (_registered) return;
    final cap = AppLicense.i.maxDevices;
    if (cap <= 0) throw 'انتهت فترة التجربة أو الترخيص';
    final (m, sha) = await _readRegistry();
    final list = _devList(m);
    final limit = min(_limitOf(m), cap);
    if (list.indexWhere((d) => d['id'] == _deviceId) < 0) {
      if (list.length >= limit) {
        throw 'وصلت للحد الأقصى لعدد الأجهزة المتزامنة ($limit). اطلب من مسؤول المكتب حذف جهاز قديم أو رفع الحد من شاشة المزامنة.';
      }
      list.add({'id': _deviceId, 'name': _deviceName(), 'added': DateTime.now().toIso8601String()});
      m['devices'] = list;
      if ((m['admin'] ?? '').toString().isEmpty) m['admin'] = _deviceId;
      await _writeRegistry(m, sha);
    }
    _registered = true;
  }

  Future<DeviceRegistry> loadRegistry() async {
    final (m, _) = await _readRegistry();
    return DeviceRegistry(_limitOf(m), (m['admin'] ?? '').toString(), _devList(m));
  }

  Future<void> _requireAdmin(Map<String, dynamic> m) async {
    final a = (m['admin'] ?? '').toString();
    if (a.isNotEmpty && a != _deviceId) throw 'هذا الإجراء للجهاز المسؤول فقط';
  }

  Future<void> setDeviceLimit(int n) async {
    final (m, sha) = await _readRegistry();
    await _requireAdmin(m);
    var v = n < 1 ? 1 : (n > 10 ? 10 : n);
    final cap = AppLicense.i.maxDevices;
    if (cap > 0 && v > cap) v = cap;
    m['limit'] = v;
    await _writeRegistry(m, sha);
  }

  Future<void> removeDevice(String id) async {
    final (m, sha) = await _readRegistry();
    await _requireAdmin(m);
    final list = _devList(m)..removeWhere((d) => d['id'] == id);
    m['devices'] = list;
    await _writeRegistry(m, sha);
    if (id == _deviceId) _registered = false;
  }

  /// يجعل هذا الجهاز هو المسؤول (مثلًا عند ضياع جهاز المسؤول القديم).
  Future<void> claimAdmin() async {
    final (m, sha) = await _readRegistry();
    m['admin'] = _deviceId;
    final list = _devList(m);
    if (list.indexWhere((d) => d['id'] == _deviceId) < 0) {
      list.add({'id': _deviceId, 'name': _deviceName(), 'added': DateTime.now().toIso8601String()});
      m['devices'] = list;
    }
    await _writeRegistry(m, sha);
    _registered = true;
  }

  // ---------- التشفير ----------
  Future<SecretKey> _key(List<int> salt) async {
    final k = base64Encode(salt);
    final c = _keyCache[k];
    if (c != null) return c;
    final key = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 100000, bits: 256)
        .deriveKeyFromPassword(password: cfg.passphrase, nonce: salt);
    _keyCache[k] = key;
    return key;
  }

  Future<String> _encrypt(String plain) async {
    // ملح واحد لكل جلسة: اشتقاق المفتاح (PBKDF2) ثقيل، فيُحسب مرة واحدة بدل كل رفع
    final salt = _sessionSalt ??= List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final key = await _key(salt);
    final box = await _aes.encrypt(utf8.encode(plain), secretKey: key);
    return jsonEncode({
      'v': 1,
      'salt': base64Encode(salt),
      'data': base64Encode(box.concatenation()),
      'updated': DateTime.now().toIso8601String(),
      'device': _deviceId,
      'hasFiles': false,
    });
  }

  /// يفك التشفير ويعيد (النص، هل تحتوي النسخة على ملفات المرفقات).
  Future<(String, bool)> _decrypt(String fileText) async {
    final j = jsonDecode(fileText);
    if (j is! Map || j['salt'] is! String || j['data'] is! String) throw 'ملف المزامنة في السحابة غير صالح';
    final salt = base64Decode(j['salt'] as String);
    final key = await _key(salt);
    try {
      final box = SecretBox.fromConcatenation(base64Decode(j['data'] as String), nonceLength: 12, macLength: 16);
      final plain = await _aes.decrypt(box, secretKey: key);
      return (utf8.decode(plain), j['hasFiles'] == true);
    } catch (_) {
      throw 'كلمة سر التشفير غير صحيحة';
    }
  }

  // ---------- العمليات ----------
  Future<SyncResult> _push(String? sha) async {
    status.value = 'جارٍ الرفع…';
    // البيانات النصية فقط: الملفات الكبيرة تستهلك ذاكرة التليفون وتسبب Out of Memory
    final text = await Backup.exportJson(withFiles: false);
    final enc = await _encrypt(text);
    final newSha = await _putRemote(enc, sha);
    await _markSynced(newSha);
    status.value = 'تم الرفع';
    return SyncResult.pushed;
  }

  Future<SyncResult> _pull(String sha) async {
    status.value = 'جارٍ التنزيل…';
    final String raw;
    try {
      raw = await _remoteRaw(sha);
    } catch (e) {
      throw '[تنزيل] $e';
    }
    final (text, hasFiles) = await _decrypt(raw);
    _muteChanges = true;
    try {
      await Backup.restoreJson(text, keepLocalFiles: !hasFiles);
    } catch (e) {
      throw '[استعادة] $e';
    } finally {
      _muteChanges = false;
    }
    await _markSynced(sha);
    status.value = 'تم التنزيل';
    return SyncResult.pulled;
  }

  Future<void> _markSynced(String sha) async {
    _lastSha = sha;
    await _setDirty(false);
    final now = DateTime.now();
    lastSync.value = now;
    try {
      await _sp?.setString('sync_sha', sha);
      await _sp?.setInt('sync_last', now.millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// مزامنة ذكية: ترفع إن تغيّرت بياناتك فقط، وتنزل إن تغيّرت السحابة فقط،
  /// وعند تغيّر الطرفين تعيد [SyncResult.conflict] ليقرر المستخدم.
  Future<SyncResult> syncNow() async {
    if (!cfg.ready) return SyncResult.notConfigured;
    if (_busy) return SyncResult.upToDate;
    _busy = true;
    try {
      status.value = 'جارٍ الفحص…';
      final remote = await _remoteSha();
      await _ensureRegistered();
      if (remote == null) return await _push(null);
      if (remote == _lastSha) {
        if (_dirty) return await _push(remote);
        status.value = 'محدّثة';
        return SyncResult.upToDate;
      }
      if (_lastSha.isNotEmpty && !_dirty) return await _pull(remote);
      status.value = 'تعارض: البيانات تغيّرت هنا وفي السحابة';
      return SyncResult.conflict;
    } catch (e) {
      status.value = 'خطأ: $e';
      return SyncResult.error;
    } finally {
      _busy = false;
    }
  }

  /// رفع قسري: يستبدل نسخة السحابة ببيانات هذا الجهاز.
  Future<SyncResult> forcePush() async {
    if (!cfg.ready) return SyncResult.notConfigured;
    if (_busy) return SyncResult.upToDate;
    _busy = true;
    try {
      final remote = await _remoteSha();
      await _ensureRegistered();
      return await _push(remote);
    } catch (e) {
      status.value = 'خطأ: $e';
      return SyncResult.error;
    } finally {
      _busy = false;
    }
  }

  /// تنزيل قسري: يستبدل بيانات هذا الجهاز بنسخة السحابة.
  Future<SyncResult> forcePull() async {
    if (!cfg.ready) return SyncResult.notConfigured;
    if (_busy) return SyncResult.upToDate;
    _busy = true;
    try {
      final remote = await _remoteSha();
      await _ensureRegistered();
      if (remote == null) throw 'لا توجد بيانات في السحابة بعد، ارفع من الجهاز الأول';
      return await _pull(remote);
    } catch (e) {
      status.value = 'خطأ: $e';
      return SyncResult.error;
    } finally {
      _busy = false;
    }
  }

  /// اختبار الإعدادات بدون تغيير أي بيانات. يعيد null عند النجاح أو رسالة الخطأ.
  Future<String?> test() async {
    try {
      await _remoteSha();
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
