import 'package:flutter/material.dart';

class AzkarCategoriesScreen extends StatelessWidget {
  const AzkarCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final categories = ['أذكار الصباح', 'أذكار المساء', 'أذكار بعد الصلاة', 'أدعية قرآنية'];
    return ListView.builder(
      itemCount: categories.length,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.all(8),
          child: ListTile(
            title: Text(categories[index]),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              // Navigate to category detail...
            },
          ),
        );
      },
    );
  }
}
