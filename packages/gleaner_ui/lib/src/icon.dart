import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GIcon extends StatelessWidget {
  const GIcon(this.name, {super.key, this.size = 24});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color =
        DefaultTextStyle.of(context).style.color ?? IconTheme.of(context).color;
    final directional =
        name.startsWith('chevron-') || name.startsWith('arrow-');

    return SvgPicture.asset(
      'assets/icons/$name.svg',
      package: 'gleaner_ui',
      width: size,
      height: size,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
      matchTextDirection: directional,
    );
  }
}
