import 'package:flutter/material.dart';

/// Écran provisoire commun, à remplacer par les vrais écrans (Mindy, #9).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.title, this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(message ?? 'Écran en cours de réalisation')),
    );
  }
}
