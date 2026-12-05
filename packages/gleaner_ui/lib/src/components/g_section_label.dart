import 'package:flutter/material.dart';

import '../tokens.dart';

class GSectionLabel extends StatelessWidget {
  const GSectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: GTokens.space6),
    child: Text(
      GTokens.westernDigits(label),
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: GTokens.of(context).a1),
    ),
  );
}
