library;

import 'dart:convert';

import 'package:wire/abstract/abstract_wire_database_service.dart';

bool isPrimitive(dynamic value) {
  return value is String ||
      value is int ||
      value is double || // or use 'value is num' to cover both int and double
      value is bool ||
      value == null;
}

mixin WireMixinWithDatabase {
  late final WireDatabaseServiceAbstract databaseService;

  Future<bool> exist(String key) => databaseService.exist(key);
  Future<dynamic> retrieve(String key) => databaseService.retrieve(key);
  // ignore: empty_catches
  Future<void> persist(String key, dynamic value) async {
    print('> WireMixinWithDatabase -> persist: key = $key | $value | isPrimitive(${isPrimitive(value)})');
    try {
      if (value == null) {
        await delete(key);
        return;
      }
      await databaseService.save(key, isPrimitive(value) ? value.toString() : jsonEncode(value));
    } catch (e) {
      print('> WireMixinWithDatabase -> failed to persist data: key = $key | $value');
    }
  }

  Future<void> delete(String key) async {
    if (await exist(key)) await databaseService.delete(key);
  }
}
