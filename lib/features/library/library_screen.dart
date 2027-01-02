import 'package:flutter/material.dart';

import '../settings/reminders_screen.dart';
import '../worship/worship_library_screen.dart';
import 'books_screen.dart';
import 'learn_screen.dart';
import 'stories_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  Widget _entry(BuildContext context, IconData icon, String title, String subtitle, Widget screen) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: primary.withValues(alpha: 0.14),
          child: Icon(icon, color: primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المكتبة')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          _entry(context, Icons.water_drop_outlined, 'الوضوء والصلاة', 'شرح مصور وصوتي خطوة بخطوة دون إنترنت', const WorshipLibraryScreen()),
          _entry(context, Icons.menu_book, 'الكتب والأقسام', 'البخاري ومسلم والتفسير والرقية وكتب التراث', const BooksScreen()),
          _entry(context, Icons.auto_stories, 'قصص الأنبياء', 'استماع وتحميل — الشيخ نبيل العوضي', const StoriesScreen()),
          _entry(context, Icons.school, 'تعليم القرآن والحفظ', 'ردد خلف الشيخ آية آية مع الحفظ دون نت', const LearnScreen()),
          _entry(context, Icons.notifications_active, 'التذكيرات', 'الصلاة على النبي وأذكار الصباح والمساء', const RemindersScreen()),
        ]),
      );
}
