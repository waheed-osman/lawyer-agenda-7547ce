import 'package:sqflite/sqflite.dart';

/// أندرويد: لا نحتاج شيئًا. (نسخة الويب تستبدل هذا الملف أثناء البناء، ونسخة ويندوز لها ملف خاص.)
Future<void> initDbFactory() async {}

/// مجلد حفظ قاعدة البيانات (الافتراضي على أندرويد).
Future<String> dbDirectory() => getDatabasesPath();
