import 'dart:io';

import 'package:gleaner_cli/src/cli.dart';

Future<void> main(List<String> args) async => exit(await runGleaner(args));
