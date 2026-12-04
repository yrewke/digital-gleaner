import 'dart:convert';
import 'dart:io';

Map<String, Object?> fixtureJson(String name) =>
    (jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map).cast();

String fixtureText(String name) => File('test/fixtures/$name').readAsStringSync();
