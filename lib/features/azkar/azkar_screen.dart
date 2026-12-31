import 'package:flutter/material.dart';
import 'azkar_categories_screen.dart';
import 'sebha_screen.dart';

class AzkarScreen extends StatelessWidget {
  final String sourceUrl;
  final VoidCallback? onOpenLibrary;

  const AzkarScreen({super.key, required this.sourceUrl, this.onOpenLibrary});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذكار والأدعية'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.menu_book), text: 'الأقسام والأدعية'),
              Tab(icon: Icon(Icons.radio_button_checked), text: 'السبحة الإلكترونية'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            AzkarCategoriesScreen(),
            SebhaScreen(),
          ],
        ),
      ),
    );
  }
}


