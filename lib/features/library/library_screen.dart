import 'package:flutter/material.dart';

import '../settings/reminders_screen.dart';
import 'books_screen.dart';
import 'learn_screen.dart';
import 'stories_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  Widget _entry(BuildContext context, IconData icon, String title, String subtitle, Widget screen) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المكتبة')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          _entry(context, Icons.auto_stories, 'قصص الأنبياء', 'استماع — الشيخ نبيل العوضي', const StoriesScreen()),
          _entry(context, Icons.school, 'تعليم القرآن والحفظ', 'ردد خلف الشيخ آية آية مع التكرار', const LearnScreen()),
          _entry(context, Icons.library_books, 'الكتب والأقسام', 'الصحيحان، التفسير، الرقية وغيرها', const BooksScreen()),
          _entry(context, Icons.notifications_active, 'التذكيرات', 'الصلاة على النبي وأذكار الصباح والمساء', const RemindersScreen()),
        ]),
      );
}
