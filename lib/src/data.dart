import 'package:wire/src/const.dart';

///
/// Created by Vladimir Cores (Minkin) on 12/06/20.
/// Github: https://github.com/vladimircores
/// License: APACHE LICENSE, VERSION 2.0
///
/// Distinguishes `refresh()` (use the stored value) from `refresh(null)`
/// (notify listeners with an explicit null).
const Object _NO_REFRESH_VALUE = Object();

enum WireDataListenersExecutionMode { SEQUENTIAL, PARALLEL }

typedef WireDataListener<T> = Future<void> Function(T value);
typedef WireDataGetter<T> = T Function(WireData<T> that);
typedef WireDataOnReset<T> = void Function(String, T);
typedef WireDataOnError<T> = Future<void> Function(dynamic error, String key, T value);

class WireDataLockToken {
  bool equal(WireDataLockToken token) => this == token;
}

class WireData<T> {
  WireData(this._key, this._onRemove, this._onReset, this._onError);

  final String _key;
  T? _value; // initial value is null

  Function(String)? _onRemove;
  WireDataOnReset<T?>? _onReset;
  WireDataOnError<T?>? _onError;
  WireDataGetter<T>? _getter;
  WireDataLockToken? _lockToken;
  WireDataListenersExecutionMode? _listenersExecutionMode;

  final _listeners = <WireDataListener<T?>>{};
  final _refreshQueue = <Future<void>>[];

  /// This property needed to distinguish between newly created and not set WireData which has value of null at the beginning
  /// And with WireData at time when it's removed, because when removing the value also set to null
  bool get isSet => _value != null;
  bool get isLocked => _lockToken != null;
  bool get isGetter => _getter != null;
  String get key => _key;
  T? get value => isGetter ? _getter!(this) : _value;
  int get numberOfListeners => _listeners.length;
  WireDataListenersExecutionMode get listenersExecutionMode => _listenersExecutionMode ?? WireDataListenersExecutionMode.SEQUENTIAL;

  set listenersExecutionMode(WireDataListenersExecutionMode mode) => _listenersExecutionMode = mode;
  set getter(WireDataGetter<T> value) => _getter = value;
  set value(T? input) {
    // print('> WireDate -> set value: ${input}');
    _guardian();
    _value = input;
    final future = refresh(input);
    future.whenComplete(() => _refreshQueue.remove(future));
    _refreshQueue.add(future);
  }

  /// Prevent any value modifications inside specific of [WireData] instance.
  /// [WireDataLockToken] token should be stored in some controller or responsible
  /// for modification entity. The purpose of this method is to restrict data changes
  /// only to the place where business logic or model related operations take place.
  bool lock(WireDataLockToken token) {
    final locked = !isLocked || _lockToken!.equal(token);
    if (locked) _lockToken = token;
    return locked; // throw ERROR__DATA_ALREADY_CLOSED
  }

  /// After calling this method with proper token [WireDataLockToken]
  /// changes to the [WireData] value will be allowed from anywhere of the system
  bool unlock(WireDataLockToken token) {
    final opened = (isLocked && _lockToken!.equal(token)) || !isLocked;
    if (opened) _lockToken = null;
    return opened; // throw ERROR__DATA_CANNOT_OPEN
  }

  Future<void> refresh([Object? optionalValue = _NO_REFRESH_VALUE]) async {
    if (_listeners.isEmpty) return;
    final valueForListener = identical(optionalValue, _NO_REFRESH_VALUE) ? value : optionalValue as T?;
    final listeners = Set<WireDataListener<T?>>.from(_listeners);
    if (listenersExecutionMode == WireDataListenersExecutionMode.PARALLEL) {
      return _refreshInParallel(listeners, valueForListener);
    } else {
      return _refreshSequentially(listeners, valueForListener);
    }
  }

  /// Notifies [listener] if it is still subscribed and forwards any error to
  /// the data error callback.
  Future<void> _notifyListener(
    WireDataListener<T?> listener,
    T? valueForListener,
  ) async {
    if (hasListener(listener)) {
      try {
        await listener(valueForListener);
      } catch (error) {
        await _onError?.call(error, key, valueForListener);
      }
    }
  }

  Future<void> _refreshInParallel(Set<WireDataListener<T?>> listeners, T? valueForListener) async {
    final futures = <Future<void>>[];
    for (final listener in listeners) {
      futures.add(Future.microtask(() => _notifyListener(listener, valueForListener)));
    }
    await Future.wait(futures);
  }

  Future<void> _refreshSequentially(Set<WireDataListener<T?>> listeners, T? valueForListener) async {
    for (final listener in listeners) {
      await Future.microtask(() => _notifyListener(listener, valueForListener));
    }
  }

  // In the call of this function isSet will return false
  Future<void> reset() async {
    _guardian();
    final previousValue = _value;
    _value = null;
    _onReset?.call(_key, previousValue);
    await refresh();
  }

  Future<void> remove({bool clean = false}) async {
    if (!clean) _guardian();
    _lockToken = null;
    await reset();
    _refreshQueue.clear();
    _onRemove?.call(_key);
    _onRemove = null;
    _onReset = null;
    _onError = null;
    _listeners.clear();
  }

  void _guardian() {
    if (isLocked) throw Exception(isGetter ? ERROR__DATA_IS_GETTER : ERROR__DATA_IS_LOCKED);
  }

  // Subscribe to updates of value but not getter because its value locked
  WireData<T> subscribe(WireDataListener<T?> listener) {
    if (isGetter) throw Exception(ERROR__SUBSCRIBE_TO_DATA_GETTER);
    if (!hasListener(listener)) {
      _listeners.add(listener);
    }
    return this;
  }

  Future<WireData<T>> unsubscribe({WireDataListener<T?>? listener, bool immediate = false}) async {
    if (isGetter) throw Exception(ERROR__SUBSCRIBE_TO_DATA_GETTER);
    if (listener != null) {
      if (hasListener(listener)) {
        Future<void> remove() async {
          _listeners.remove(listener);
        }

        final isRefreshing = _refreshQueue.isNotEmpty;
        final shouldWaitForRefresh = isRefreshing && !immediate;

        if (shouldWaitForRefresh) {
          await Future.wait(_refreshQueue).whenComplete(remove);
        } else {
          await remove();
        }
      }
    } else {
      _listeners.clear();
    }
    return this;
  }

  bool hasListener(WireDataListener<T?> listener) {
    return _listeners.contains(listener);
  }
}
