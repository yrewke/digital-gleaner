import 'package:flutter/material.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

void main() => runApp(const DigitalGleanerApp());

class DigitalGleanerApp extends StatelessWidget {
  const DigitalGleanerApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'Digital Gleaner',
    home: Scaffold(body: GleanerPlaceholder()),
  );
}
