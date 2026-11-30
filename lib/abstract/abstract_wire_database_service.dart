library;

abstract class WireDatabaseServiceAbstract {
  Future<bool> init([String? key]);
  Future<bool> exist(String key);
  Future<dynamic> retrieve(String key);
  Future<void> save(String key, dynamic data);
  Future<void> delete(String key);
}
