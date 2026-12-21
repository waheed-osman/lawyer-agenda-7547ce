import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/db.dart';
import '../../data/models.dart';
import '../../services/export.dart';
import '../../services/security.dart';
import '../lawyer/lawyer_profile.dart';

class _PrepPage {
  final String label;
  final String path;
  final Uint8List bytes;
  _PrepPage({required this.label, required this.path, required this.bytes});
}

/// أداة تجهيز المستندات وتحويلها إلى PDF مع تصدير وحفظ تلقائي داخل مجلد باسم الموكل.
class DocPrepScreen extends StatefulWidget {
  final String initialClientName;
  const DocPrepScreen({super.key, this.initialClientName = ''});

  @override
  State<DocPrepScreen> createState() => _DocPrepScreenState();
}

class _DocPrepScreenState extends State<DocPrepScreen> {
  final _picker = ImagePicker();
  final _clientCtrl = TextEditingController();
  final _titleCtrl = TextEditingController(text: 'مستندات دعوى');
  final List<_PrepPage> _pages = [];
  List<Client> _clients = [];
  bool _includeCover = true;
  bool _busy = false;
  List<File> _savedClientFiles = [];
  String _lastSavedPath = '';

  @override
  void initState() {
    super.initState();
    _clientCtrl.text = widget.initialClientName;
    _loadClients();
    _loadSavedFiles();
  }

  @override
  void dispose() {
    _clientCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    try {
      final list = await Db.i.clients();
      if (!mounted) return;
      setState(() => _clients = list);
    } catch (_) {}
  }

  String _safeName(String raw, String fallback) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_').replaceAll(RegExp(r'\s+'), ' ');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  Future<Directory> _clientFolder(String clientName) async {
    final base = await getApplicationDocumentsDirectory();
    final safeClient = _safeName(clientName, 'موكل_عام');
    final dir = Directory(p.join(base.path, 'مجلدات_الموكلين', safeClient));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _loadSavedFiles() async {
    if (kIsWeb) return;
    final name = _clientCtrl.text.trim();
    if (name.isEmpty) {
      if (mounted) setState(() => _savedClientFiles = []);
      return;
    }
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(base.path, 'مجلدات_الموكلين', _safeName(name, 'موكل_عام')));
      if (!await dir.exists()) {
        if (mounted) setState(() => _savedClientFiles = []);
        return;
      }
      final files = (await dir.list().toList())
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.pdf'))
          .toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      if (mounted) setState(() => _savedClientFiles = files);
    } catch (_) {}
  }

  Future<void> _pickImages(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        final picked = await Security.guard(() => _picker.pickMultiImage(imageQuality: 85));
        if (picked.isEmpty) return;
        for (final xf in picked) {
          final bytes = await xf.readAsBytes();
          _pages.add(_PrepPage(
            label: 'صفحة ${_pages.length + 1}',
            path: xf.path,
            bytes: bytes,
          ));
        }
      } else {
        final xf = await Security.guard(() => _picker.pickImage(source: ImageSource.camera, imageQuality: 85));
        if (xf == null) return;
        final bytes = await xf.readAsBytes();
        _pages.add(_PrepPage(
          label: 'صفحة ${_pages.length + 1}',
          path: xf.path,
          bytes: bytes,
        ));
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) toast(context, 'تعذّر إضافة الصورة: $e');
    }
  }

  String _mimeFor(String filePath) {
    final ext = p.extension(filePath).toLowerCase();
    if (ext == '.png') return 'image/png';
    if (ext == '.webp') return 'image/webp';
    return 'image/jpeg';
  }

  String _buildHtml() {
    final clientName = _clientCtrl.text.trim().isEmpty ? 'غير محدد' : _clientCtrl.text.trim();
    final docTitle = _titleCtrl.text.trim().isEmpty ? 'مستندات دعوى' : _titleCtrl.text.trim();
    final buf = StringBuffer();

    buf.write('''<!doctype html>
<html dir="rtl" lang="ar">
<head>
<meta charset="utf-8">
<style>
  @page { size: A4; margin: 12mm; }
  body { font-family: sans-serif; direction: rtl; text-align: right; color: #111; margin: 0; }
  .cover { border: 2px solid #1F3A5F; border-radius: 10px; padding: 28px; page-break-after: always; }
  .cover h1 { color: #1F3A5F; font-size: 26px; margin-top: 0; border-bottom: 2px solid #B8860B; padding-bottom: 10px; }
  .meta { font-size: 16px; margin: 10px 0; }
  .small { font-size: 12px; color: #555; margin-top: 30px; }
  .page { page-break-after: always; text-align: center; }
  .page:last-child { page-break-after: auto; }
  .page-label { font-size: 12px; color: #1F3A5F; font-weight: bold; margin-bottom: 6px; text-align: right; }
  img { max-width: 100%; max-height: 255mm; object-fit: contain; border: 1px solid #ddd; }
</style>
</head>
<body>''');

    if (_includeCover) {
      buf.write('''
<div class="cover">
  <h1>${Export.esc(docTitle)}</h1>
  <div class="meta"><strong>اسم الموكل:</strong> ${Export.esc(clientName)}</div>
  <div class="meta"><strong>عدد المستندات / الصفحات:</strong> ${_pages.length}</div>
  <div class="meta"><strong>تاريخ التجهيز:</strong> ${Export.esc(fmtDate(DateTime.now()))}</div>
  <ol>''');
      for (final pg in _pages) {
        buf.write('<li>${Export.esc(pg.label)}</li>');
      }
      buf.write('</ol>');
      if (LawyerProfile.current.isFilled) {
        buf.write('<p class="small"><strong>${Export.esc(LawyerProfile.current.signatureLine)}</strong></p>');
      }
      buf.write('<p class="small">تم التجهيز بواسطة تطبيق أجندة المحامي القانونية</p></div>');
    }

    for (var i = 0; i < _pages.length; i++) {
      final pg = _pages[i];
      final mime = _mimeFor(pg.path);
      final b64 = base64Encode(pg.bytes);
      buf.write('''
<div class="page">
  <div class="page-label">${i + 1} / ${_pages.length} — ${Export.esc(pg.label)}</div>
  <img src="data:$mime;base64,$b64" alt="page ${i + 1}" />
</div>''');
    }

    buf.write('</body></html>');
    return buf.toString();
  }

  Future<String?> _saveBytesToClientFolder(Uint8List bytes) async {
    if (kIsWeb) return null;
    final clientName = _clientCtrl.text.trim();
    final folder = await _clientFolder(clientName);
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}';
    final fileName = '${_safeName(_titleCtrl.text, 'مستندات')}_$stamp.pdf';
    final file = File(p.join(folder.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    _lastSavedPath = file.path;
    await _loadSavedFiles();
    return file.path;
  }

  Future<void> _exportPdf({bool shareAfter = false}) async {
    if (_pages.isEmpty) {
      toast(context, 'أضف صورة مستند واحدة على الأقل أولًا');
      return;
    }
    if (_clientCtrl.text.trim().isEmpty) {
      toast(context, 'اكتب اسم الموكل أو اختره لحفظ المجلد باسمه');
      return;
    }
    setState(() => _busy = true);
    try {
      final html = _buildHtml();
      final pdfName = _safeName(_titleCtrl.text, 'مستندات');
      String? savedPath;

      await Security.guard(() => Printing.layoutPdf(
            name: '${_safeName(_clientCtrl.text, 'موكل')}_$pdfName',
            onLayout: (format) async {
              final bytes = await Printing.convertHtml(format: format, html: html);
              savedPath = await _saveBytesToClientFolder(bytes);
              return bytes;
            },
          ));

      if (!mounted) return;
      if (savedPath != null) {
        toast(context, 'تم حفظ الملف في مجلد الموكل بنجاح');
        if (shareAfter) {
          await Security.guard(() => Share.shareXFiles(
                [XFile(savedPath!)],
                text: '${_titleCtrl.text.trim()} - ${_clientCtrl.text.trim()}',
              ));
        }
      }
    } catch (e) {
      if (mounted) toast(context, 'تعذّر تجهيز ملف PDF: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _renamePage(int index) async {
    final ctrl = TextEditingController(text: _pages[index].label);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسمية المستند'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'مثال: بطاقة الرقم القومي، التوكيل...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    if (res != null && res.isNotEmpty) {
      setState(() {
        _pages[index] = _PrepPage(label: res, path: _pages[index].path, bytes: _pages[index].bytes);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تجهيز المستندات PDF')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('بيانات مجلد الموكل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  if (_clients.isNotEmpty)
                    DropdownButtonFormField<String>(
                      value: null,
                      decoration: const InputDecoration(
                        labelText: 'اختر موكلًا مسجلًا (اختياري)',
                        prefixIcon: Icon(Icons.person_search_outlined),
                      ),
                      items: [
                        for (final c in _clients)
                          DropdownMenuItem(value: c.name, child: Text(c.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          _clientCtrl.text = v;
                          _loadSavedFiles();
                        }
                      },
                    ),
                  if (_clients.isNotEmpty) const SizedBox(height: 10),
                  TextField(
                    controller: _clientCtrl,
                    onChanged: (_) => _loadSavedFiles(),
                    decoration: const InputDecoration(
                      labelText: 'اسم الموكل (يُحفظ المجلد بهذا الاسم)',
                      prefixIcon: Icon(Icons.folder_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان ملف PDF',
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إضافة صفحة غلاف وفهرس للمستندات'),
                    value: _includeCover,
                    onChanged: (v) => setState(() => _includeCover = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _pickImages(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('تصوير مستند'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _pickImages(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('اختيار صور'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_pages.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.document_scanner_outlined, size: 46, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 8),
                    Text(
                      'أضف صور البطاقات أو التوكيلات أو المستندات لتحويلها إلى ملف PDF واحد مرتب جاهز للرفع أو الطباعة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.outline),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الصفحات المضافة (${_pages.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                TextButton(
                  onPressed: () => setState(() => _pages.clear()),
                  child: const Text('مسح الكل'),
                ),
              ],
            ),
            for (var i = 0; i < _pages.length; i++)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _pages[i].bytes,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: Text(_pages[i].label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('صفحة ${i + 1} من ${_pages.length}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'إعادة تسمية',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => _renamePage(i),
                      ),
                      if (i > 0)
                        IconButton(
                          tooltip: 'تحريك لأعلى',
                          icon: const Icon(Icons.arrow_upward, size: 20),
                          onPressed: () => setState(() {
                            final item = _pages.removeAt(i);
                            _pages.insert(i - 1, item);
                          }),
                        ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.crimson),
                        onPressed: () => setState(() => _pages.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _exportPdf(shareAfter: false),
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.picture_as_pdf_rounded),
            label: const Text('تصدير PDF وحفظ في مجلد الموكل'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _exportPdf(shareAfter: true),
            icon: const Icon(Icons.share_outlined),
            label: const Text('تصدير وحفظ + مشاركة الملف'),
          ),
          if (_lastSavedPath.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'آخر ملف محفوظ:
$_lastSavedPath',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
          if (_savedClientFiles.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'الملفات المحفوظة في مجلد الموكل (${_savedClientFiles.length})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 6),
            for (final f in _savedClientFiles)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf, color: AppColors.crimson),
                  title: Text(p.basename(f.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(fmtBytes(f.lengthSync())),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'عرض / طباعة',
                        icon: const Icon(Icons.print_outlined),
                        onPressed: () async {
                          final bytes = await f.readAsBytes();
                          await Security.guard(() => Printing.layoutPdf(
                                name: p.basenameWithoutExtension(f.path),
                                onLayout: (_) async => bytes,
                              ));
                        },
                      ),
                      IconButton(
                        tooltip: 'مشاركة',
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () => Security.guard(() => Share.shareXFiles([XFile(f.path)])),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
