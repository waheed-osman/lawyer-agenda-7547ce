import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../features/lawyer/lawyer_profile.dart';
import 'db.dart';

/// JSON backup / restore. Attachment images and library files (PDF/Word) are
/// embedded as base64 so that a single file contains everything.
class Backup {
  static const _tables = [
    'clients', 'cases', 'sessions', 'history', 'attachments', 'payments', 'templates',
    'documents', 'appointments', // أُضيفت في الإصدار 2
    'library_files', // أُضيفت في الإصدار 3 (النسخ القديمة بدونها تُستعاد عادي)
    'courts', // أُضيفت في الإصدار 4
    'links', // أُضيفت في الإصدار 5
    'obligations', 'obligation_payments', // أُضيفت في الإصدار 8
    'admin_notes', 'admin_files' // أُضيفت في الإصدار 11
  ];

  /// الجداول التي يشير عمود file فيها لملف داخل مجلد التطبيق، فيُضمَّن في النسخة base64.
  static const _fileTables = {'attachments', 'library_files', 'admin_files'};

  /// اسم ملف النسخة الاحتياطية بتاريخ ووقت اليوم.
  static String fileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'agenda_backup_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}.json';
  }

  /// نص JSON للنسخة الاحتياطية (يُستخدم على الويب مباشرة).
  static Future<String> exportJson({bool withFiles = true}) async {
    final d = await Db.i.db;
    final tables = <String, Object?>{};
    for (final t in _tables) {
      final rows = await d.query(t);
      if (_fileTables.contains(t) && !kIsWeb && withFiles) {
        final out = <Map<String, Object?>>[];
        for (final r in rows) {
          final m = Map<String, Object?>.from(r);
          final f = AppFiles.resolve(m['file'] as String);
          m['data'] = await f.exists() ? base64Encode(await f.readAsBytes()) : null;
          out.add(m);
        }
        tables[t] = out;
      } else {
        tables[t] = rows;
      }
    }
    final data = {
      'app': 'lawyer_agenda',
      'version': 5,
      'hasFiles': !kIsWeb && withFiles,
      'created': DateTime.now().toIso8601String(),
      'tables': tables,
      'profile': LawyerProfile.exportMap(),
    };
    return jsonEncode(data);
  }

  /// Creates the backup file in a temp folder and returns it.
  static Future<File> export() async {
    final json = await exportJson();
    final tmp = await getTemporaryDirectory();
    final file = File(p.join(tmp.path, fileName()));
    await file.writeAsString(json);
    return file;
  }

  /// Replaces ALL current data with the content of [file].
  static Future<void> restore(File file) async => restoreJson(await file.readAsString());

  /// Replaces ALL current data with the backup JSON text [text].
  /// آمن ضد الفشل: لا تُمسح الملفات القديمة إلا بعد نجاح فك الترميز ونجاح معاملة قاعدة البيانات.
  static Future<void> restoreJson(String text, {bool keepLocalFiles = false}) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map || decoded['app'] != 'lawyer_agenda' || decoded['tables'] is! Map) {
      throw const FormatException('ملف النسخة الاحتياطية غير صالح');
    }
    final tables = decoded['tables'] as Map;

    // 1) نجهّز الصفوف والملفات في الذاكرة أولًا للتأكد من سلامة النسخة قبل لمس البيانات الحالية.
    final preparedRows = <String, List<Map<String, Object?>>>{};
    final filesToWrite = <String, List<int>>{};
    for (final t in _tables) {
      final rows = (tables[t] as List?) ?? const [];
      final out = <Map<String, Object?>>[];
      for (final r in rows) {
        final m = Map<String, Object?>.from(r as Map);
        if (_fileTables.contains(t)) {
          final data = m.remove('data') as String?;
          if (data != null && !kIsWeb) {
            filesToWrite[m['file'] as String] = base64Decode(data);
          }
        }
        out.add(m);
      }
      preparedRows[t] = out;
    }

    // 2) نستبدل بيانات قاعدة البيانات داخل Transaction واحدة ذرية.
    final d = await Db.i.db;
    await d.transaction((txn) async {
      for (final t in _tables.reversed) {
        await txn.delete(t);
      }
      for (final t in _tables) {
        for (final m in preparedRows[t] ?? const <Map<String, Object?>>[]) {
          await txn.insert(t, m);
        }
      }
    });

    // 3) فقط بعد نجاح الـ Transaction، نستبدل الملفات المحلية بأمان.
    if (!kIsWeb && !keepLocalFiles && await AppFiles.dir.exists()) {
      final keepNames = filesToWrite.keys.map((f) => AppFiles.resolve(f).path).toSet();
      await for (final e in AppFiles.dir.list()) {
        try {
          if (e is File && !keepNames.contains(e.path)) {
            await e.delete();
          }
        } catch (_) {}
      }
    }
    if (!kIsWeb) {
      for (final entry in filesToWrite.entries) {
        final target = AppFiles.resolve(entry.key);
        await target.parent.create(recursive: true);
        await target.writeAsBytes(entry.value);
      }
    }

    await LawyerProfile.importMap(decoded['profile']);
    Db.i.changed();
  }
}
