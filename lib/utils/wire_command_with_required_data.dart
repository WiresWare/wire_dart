library;

import 'package:wire/utils/wire_command_with_wire_data.dart';

abstract class WireCommandWithRequiredData<T> extends WireCommandWithWireData<T> {
  WireCommandWithRequiredData({List<String> requiredDataKeys = const []}) {
    if (requiredDataKeys.isNotEmpty) {
      whenReady = Future(() async {
        final dataMap = await getMany(requiredDataKeys);
        return Future.value(dataMap);
      });
    } else {
      whenReady = Future.value({});
    }
  }

  late Future<Map<String, dynamic>> whenReady;
}
