import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import 'azkar_data.dart';

/// قائمة مجموعات الأذكار.
class AzkarScreen extends StatelessWidget {
  const AzkarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFF4DB69B) : AppColors.emerald;

    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final g in azkarGroups)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: CircleAvatar(
                  backgroundColor: accent.withValues(alpha: 0.14),
                  child: Icon(Icons.auto_awesome, color: accent),
                ),
                title: Text(g.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${g.items.length} ذكر'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ZikrGroupScreen(group: g))),
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'اضغط على الذكر لينقص العدّاد مع اهتزاز خفيف. راجع النصوص قبل الاعتماد عليها.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class ZikrGroupScreen extends StatefulWidget {
  final ZikrGroup group;
  const ZikrGroupScreen({super.key, required this.group});
  @override
  State<ZikrGroupScreen> createState() => _ZikrGroupScreenState();
}

class _ZikrGroupScreenState extends State<ZikrGroupScreen> {
  late List<int> _left = [for (final z in widget.group.items) z.count];
  double _fontSize = 20;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFF4DB69B) : AppColors.emerald;
    final items = widget.group.items;
    final completed = _left.where((v) => v == 0).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.title),
        actions: [
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease),
            onPressed: _fontSize > 16 ? () => setState(() => _fontSize -= 2) : null,
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase),
            onPressed: _fontSize < 30 ? () => setState(() => _fontSize += 2) : null,
          ),
          IconButton(
            tooltip: 'إعادة العدّاد',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => setState(() => _left = [for (final z in items) z.count]),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        itemCount: items.length + 1,
        itemBuilder: (c, idx) {
          if (idx == 0) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('اضغط على البطاقة للعد التنازلي', style: TextStyle(fontSize: 13)),
                  Text(
                    'المكتمل: $completed / ${items.length}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: accent),
                  ),
                ],
              ),
            );
          }

          final i = idx - 1;
          final z = items[i];
          final remaining = _left[i];
          final done = remaining == 0;
          final progress = z.count == 0 ? 1.0 : ((z.count - remaining) / z.count).clamp(0.0, 1.0);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: done
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      setState(() => _left[i]--);
                    },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          z.text,
                          style: TextStyle(
                            fontSize: _fontSize,
                            height: 1.9,
                            color: done
                                ? Theme.of(c).colorScheme.onSurface.withValues(alpha: 0.48)
                                : Theme.of(c).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(z.source, style: Theme.of(c).textTheme.bodySmall),
                            ),
                            IconButton(
                              tooltip: 'نسخ الذكر',
                              icon: const Icon(Icons.copy_rounded, size: 19),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: z.text));
                                ScaffoldMessenger.of(c).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ الذكر'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 4),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: done ? AppColors.emerald : accent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: done
                                  ? const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.check, color: Colors.white, size: 16),
                                        SizedBox(width: 4),
                                        Text('تم', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                      ],
                                    )
                                  : Text(
                                      '$remaining / ${z.count}',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: accent.withValues(alpha: 0.10),
                    valueColor: AlwaysStoppedAnimation<Color>(done ? AppColors.emerald : accent),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
