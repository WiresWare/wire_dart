import 'package:test/test.dart';
import 'package:wire/wire.dart';

typedef UserVO = Map<String, dynamic>;

class TestWireMiddleware extends WireMiddleware {
  TestWireMiddleware(this.simpleDataStorage);

  Map<String, dynamic> simpleDataStorage;
  Function(dynamic, String, dynamic)? onDataErrorCallback;
  final List<Object?> sentScopes = [];
  int resetCount = 0;

  @override
  Future<void> onAdd(Wire<dynamic> wire) async {
    print('> TestWireMiddleware -> onAdd: Wire.signal = ${wire.signal}');
  }

  @override
  Future<void> onData(String key, prevValue, nextValue) async {
    print(
      '> TestWireMiddleware -> onData: key = '
      '${key} | $prevValue | $nextValue',
    );
    if (nextValue != null)
      simpleDataStorage[key] = nextValue;
    else
      simpleDataStorage.remove(key);
  }

  @override
  Future<void> onRemove(String signal, [Object? scope, listener]) async {
    print(
      '> TestWireMiddleware -> onRemove: signal = '
      '${signal} | $scope | $listener',
    );
  }

  @override
  Future<void> onSend(String? signal, [data, scope]) async {
    sentScopes.add(scope);
    print(
      '> TestWireMiddleware -> onSend: signal = '
      '${signal} | $data | $scope',
    );
  }

  @override
  Future<void> onDataError(error, String key, value) async {
    print(
      '> TestWireMiddleware -> onDataError: key = '
      '${key} | $error | $value',
    );
    onDataErrorCallback?.call(error, key, value);
  }

  @override
  Future<void> onReset(String key, value) async {
    resetCount++;
    print(
      '> TestWireMiddleware -> onReset: key = '
      '${key} | $value',
    );
    simpleDataStorage.remove(key);
  }
}

void main() {
  const GROUP_1_TITLE = '1. Subscriptions';
  const GROUP_2_TITLE = '2. Purge and remove';
  const GROUP_3_TITLE = '3. Data access';
  const GROUP_4_TITLE = '4. Data lock/unlock';
  const GROUP_5_TITLE = '5. Data getters';
  const GROUP_6_TITLE = '6. Chain of commands';
  const GROUP_7_TITLE = '7. Remove filters and middleware notifications';
  const GROUP_8_TITLE = '8. Public API surface';
  const GROUP_9_TITLE = '9. Utilities';

  group(GROUP_1_TITLE, () {
    const SIGNAL_G1 = 'SIGNAL';
    const SIGNAL_COUNTER = 'SIGNAL_COUNTER';
    const SIGNAL_WITH_ERROR = 'SIGNAL_WITH_ERROR';
    const SIGNAL_NOT_REGISTERED = 'SIGNAL_NOT_REGISTERED';

    const TEST_CASE_1_0 = '1.0. Send Signal';
    const TEST_CASE_1_1 = '1.1. Has Signal';
    const TEST_CASE_1_2 = '1.2. Unregistered Signal';
    const TEST_CASE_1_3 = '1.3. Detach Signal';
    const TEST_CASE_1_4 = '1.4. Counter Signal with 2 replies';
    const TEST_CASE_1_5 = '1.5. Test put/find';
    const TEST_CASE_1_6 = '1.6. Add many and remove by scope';
    const TEST_CASE_1_7 = '1.7. Remove all by listener';

    const SCOPE = Object();

    Future<dynamic> listener_string(String? data, int wid) async {
      print('> \t WireListener -> STRING \t data: ${data} - receives only data of String type or null');
    }

    Future<dynamic> listener_boolean(bool? data, int wid) async {
      print('> \t WireListener -> BOOLEAN \t data: ${data} - receives only data of Boolean type or null');
    }

    Future<dynamic> listener_dynamic(dynamic data, int wid) async {
      print('> \t WireListener -> DYNAMIC \t data: ${data} - receives all types of data');
    }

    final wireToAttach = Wire<String>(SCOPE, 'wire_signal_attached', (dynamic data, wid) async {
      final wire = Wire.get(wireId: wid).single;
      print('> \t WireListener on attached wire: "${wire.signal}" with data: ${data}');
    });

    setUpAll(() async {
      print('> 1: Setup -> Cleanup everything');
      await Wire.purge(withMiddleware: true);
      print('> 1: Setup -> Add signal $SIGNAL_G1 with dynamic WireListener');
      print('> \t\t Dynamic listener (with specified data type) will react on any signal');
      await Wire.add<dynamic>(SCOPE, SIGNAL_G1, listener_dynamic);
      print('> 1: Setup -> Add signal $SIGNAL_G1 with string WireListener');
      await Wire.add<String>(SCOPE, SIGNAL_G1, listener_string);
      print('> 1: Setup -> Add signal $SIGNAL_G1 with boolean WireListener');
      await Wire.add<bool>(SCOPE, SIGNAL_G1, listener_boolean);
      print('> 1: Setup -> Attach pre-created signal ${wireToAttach.signal} with string WireListener');
      Wire.attach(wireToAttach);
      await Wire.add(SCOPE, SIGNAL_WITH_ERROR, (_, __) async {
        return 1;
      });
      await Wire.add(SCOPE, SIGNAL_WITH_ERROR, (_, __) async {
        throw Exception('Error processing signal');
      });
    });

    test(TEST_CASE_1_0, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_0 ');
      print('> ===========================================================================');
      print('> 1.0.1 -> Send signal: $SIGNAL_G1 data == null - all three WireListeners should receive the signal');
      expect((await Wire.send(SIGNAL_G1)).signalHasNoSubscribers, isFalse);
      print('> 1.0.2 -> Send signal: $SIGNAL_G1 with STRING data - WireListeners that expect data type <String> receive or null');
      expect((await Wire.send(SIGNAL_G1, payload: 'STRING_DATA')).signalHasNoSubscribers, isFalse);
      print('> 1.0.3 -> Send signal: $SIGNAL_G1 with BOOLEAN data');
      expect((await Wire.send(SIGNAL_G1, payload: false)).signalHasNoSubscribers, isFalse);
      print('> 1.0.3 -> Send attached ${wireToAttach.signal} signal without data (=null)');
      expect((await Wire.send(wireToAttach.signal)).signalHasNoSubscribers, isFalse);
      print('> 1.0.4 -> When one of the listener of the signal throw an error it will be catch and returned in the WireTransferError.results array. Wires that have replies wont be removed.');
      expect(
        () => Wire.send(SIGNAL_WITH_ERROR).then((WireSendResults results) {
          if (results.hasError) throw results.list.firstWhere((item) => item is WireSendError);
        }),
        throwsA(isA<WireSendError>()),
      );
    });

    test(TEST_CASE_1_1, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_1 ');
      print('> ===========================================================================');
      print('> 1.1.1 -> Check if signal ($SIGNAL_G1) exists in communication layer');
      expect(Wire.has(signal: SIGNAL_G1), isTrue);
      print('> 1.1.2 -> Wire.has(signal: SIGNAL_NOT_REGISTERED) == isFalse');
      expect(Wire.has(signal: SIGNAL_NOT_REGISTERED), isFalse);
      print('> 1.1.3 -> Wire.has(signal: "RANDOM_SIGNAL") == isFalse');
      expect(Wire.has(signal: 'RANDOM_SIGNAL'), isFalse);
      print('> 1.1.4 -> Wire.has(wire: wireToAttach) == isTrue');
      expect(Wire.has(wire: wireToAttach), isTrue);
    });

    test(TEST_CASE_1_2, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_2 ');
      print('> ===========================================================================');
      print('> 1.2.1 -> Wire.send(SIGNAL_NOT_REGISTERED) == isTrue');
      expect((await Wire.send(SIGNAL_NOT_REGISTERED)).signalHasNoSubscribers, isTrue);
      print('> 1.2.2 -> Wire.send("RANDOM") == isTrue');
      expect((await Wire.send('RANDOM')).signalHasNoSubscribers, isTrue);
    });

    test(TEST_CASE_1_3, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_3 ');
      print('> ===========================================================================');
      print('> 1.3.1 -> Wire.detach(wireToAttach) == isTrue');
      expect(await Wire.detach(wireToAttach), isTrue);
      print('> 1.3.2 -> Wire.send(wireToAttach.signal) == isTrue - because there is no Wires (listeners) for that signal');
      expect((await Wire.send(wireToAttach.signal)).signalHasNoSubscribers, isTrue);
    });

    test(TEST_CASE_1_4, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_4 ');
      print('> ===========================================================================');
      print('> TEST REPLIES for Wire.add(SCOPE, SIGNAL_COUNTER, (dynamic _, wid) {}, replies: 2');
      Wire.add(SCOPE, SIGNAL_COUNTER, (dynamic _, wid) async {
        final wire = Wire.get(wireId: wid).single;
        print('1.4. -> Response on ${wire.signal} replies left: ${wire.replies}');
      }, replies: 2);
      print('> 1.4.1 -> Wire.send(SIGNAL_COUNTER) == isFalse');
      expect((await Wire.send(SIGNAL_COUNTER)).signalHasNoSubscribers, isFalse);
      print('> 1.4.2 -> Wire.send(SIGNAL_COUNTER) == isTrue - True means that there is not more wires with that signal left');
      expect((await Wire.send(SIGNAL_COUNTER)).signalHasNoSubscribers, isTrue);
    });

    test(TEST_CASE_1_5, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_5 ');
      print('> ===========================================================================');
      print('> TEST put/find instances by their type, the instance should be preserved');

      final putFindTestObject = PutFindTestObject();
      print('> 1.5.1 -> Put object of type ${putFindTestObject.runtimeType} to Wire');
      Wire.put<PutFindTestObject>(putFindTestObject);
      print('> 1.5.2 -> Find object of type ${putFindTestObject.runtimeType}');
      expect(Wire.find<PutFindTestObject>() == putFindTestObject, isTrue);
    });

    test(TEST_CASE_1_6, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_6 ');
      print('> ===========================================================================');
      print('> TEST for add many signals/listener for the scope and remove them all by that scope');

      final scope = PutFindTestObject();
      const SIGNAL_NEW = 'SIGNAL_NEW';

      await Wire.addMany(scope, {
        SIGNAL_G1: (_, __) async {
          print('> $TEST_CASE_1_6 -> Hello from $SIGNAL_G1');
          return false;
        },
        SIGNAL_NEW: (_, __) async {
          print('> $TEST_CASE_1_6 -> Hello from $SIGNAL_NEW');
          return SIGNAL_NEW;
        },
        SIGNAL_COUNTER: (_, __) async {
          print('> $TEST_CASE_1_6 -> Hello from $SIGNAL_COUNTER');
          return 1;
        },
      });

      print('> 1.6.1 -> Check if added signals exist');
      expect(Wire.get(signal: SIGNAL_G1).isNotEmpty, isTrue);
      expect(Wire.get(signal: SIGNAL_NEW).isNotEmpty, isTrue);
      expect(Wire.get(signal: SIGNAL_COUNTER).isNotEmpty, isTrue);

      print('> 1.6.2 -> Send signal to verify their work');
      expect((await Wire.send(SIGNAL_G1)).list.first, false);
      expect((await Wire.send(SIGNAL_NEW)).list.first, SIGNAL_NEW);
      expect((await Wire.send(SIGNAL_COUNTER)).list.first, 1);

      print('> 1.6.3 -> Call Wire.removeAllByScope(scope) -> existed == true');
      expect(await Wire.remove(scope: scope), isTrue);
      expect(await Wire.remove(scope: scope), isFalse);

      print('> 1.6.4 -> Check no signals after removal - returned list is empty');
      expect(Wire.get(scope: scope).isEmpty, isTrue);
    });

    test(TEST_CASE_1_7, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_1_7 ');
      print('> ===========================================================================');
      print('> TEST Remove all signals by listener');
      final Wire<dynamic> wire = await Wire.add(PutFindTestObject(), 'some_random_signal', listener_dynamic);
      expect(Wire.has(wire: wire), isTrue);
      expect(Wire.get(listener: listener_dynamic).length, 2);
      expect(await Wire.remove(listener: listener_dynamic), isTrue);
      // expect(Wire.get(listener: listener_dynamic).isEmpty, isTrue);
    });
  });

  group(GROUP_2_TITLE, () {
    const SIGNAL_G2 = 'G2_SIGNAL_SUBSCRIPTION';
    const SIGNAL_G2_2 = 'G2_SIGNAL_SUBSCRIPTION_2';
    final SCOPE = Object();

    Future<dynamic> listener(dynamic data, int wid) async {
      final wire = Wire.get(wireId: wid).single;
      print('2. -> Response on ${wire.signal} with data: ${data}');
    }

    final testWire = Wire(SCOPE, 'wire_signal_2', listener);

    final testMiddleware = TestWireMiddleware({});

    setUp(() async {
      print('> ===========================================================================');
      print('> $GROUP_2_TITLE ');
      print('> ===========================================================================');

      await Wire.purge(withMiddleware: true);

      await Wire.add(SCOPE, SIGNAL_G2, listener);
      await Wire.add(SCOPE, SIGNAL_G2_2, listener);
      Wire.attach(testWire);
      Wire.middleware(testMiddleware);
    });

    const TEST_CASE_2_1 = '2.1 Purge';

    test(TEST_CASE_2_1, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_2_1 ');
      print('> ===========================================================================');
      print('> 2.1.1 -> Wire.has(wire: ${testWire}) == isTrue');
      expect(Wire.has(wire: testWire), isTrue);
      print('> 2.1.2 -> Wire.has(signal: $SIGNAL_G2) == isTrue');
      expect(Wire.has(signal: SIGNAL_G2), isTrue);

      print('> ======================= PURGE =======================');
      await Wire.purge(withMiddleware: true);

      print('> 2.1.4 -> Wire.send(SIGNAL) == isTrue');
      expect((await Wire.send(SIGNAL_G2)).signalHasNoSubscribers, isTrue);
      print('> 2.1.5 -> Wire.has(wire: testWire) == isFalse');
      expect(Wire.has(wire: testWire), isFalse);
      print('> 2.1.6 -> Wire.has(signal: SIGNAL) == isFalse');
      expect(Wire.has(signal: SIGNAL_G2), isFalse);

      print('> 2.1.7 -> Wire.get(signal: SIGNAL_G2) == isEmpty');
      expect(Wire.get(signal: SIGNAL_G2), isEmpty);
      print('> 2.1.8 -> Wire.get(signal: SIGNAL_G2_2) == isEmpty');
      expect(Wire.get(signal: SIGNAL_G2_2), isEmpty);
      print('> 2.1.9 -> Wire.get(signal: testWire.signal) == isEmpty');
      expect(Wire.get(signal: testWire.signal), isEmpty);
      print('> 2.1.10 -> Wire.get(scope: SCOPE) == isEmpty');
      expect(Wire.get(scope: SCOPE), isEmpty);
      print('> 2.1.11 -> Wire.get(listener: listener) == isEmpty');
      expect(Wire.get(listener: listener), isEmpty);
    });

    const TEST_CASE_2_2 = '2.2 Remove';

    test(TEST_CASE_2_2, () async {
      print('> ===========================================================================');
      print('> $TEST_CASE_2_2 ');
      print('> ===========================================================================');
      Wire.add(SCOPE, SIGNAL_G2, (dynamic data, wid) async => {print('> \t\t $SIGNAL_G2 response with data: $data')});
      print('> 2.2.1 -> Wire.get(listener: listener) == isEmpty');
      expect((await Wire.send(SIGNAL_G2, payload: 'Dynamic Value')).signalHasNoSubscribers, isFalse);
      print('> 2.2.2 -> Wire.has(signal: SIGNAL_G2) == isTrue');
      expect(Wire.has(signal: SIGNAL_G2), isTrue);
      print('> ======================= REMOVE SIGNAL_G2 =======================');
      await Wire.remove(signal: SIGNAL_G2);
      print('> 2.2.3 -> Wire.has(signal: SIGNAL_G2) == isFalse');
      expect(Wire.has(signal: SIGNAL_G2), isFalse);
      expect(Wire.get(signal: SIGNAL_G2), isEmpty);
    });
  });

  group(GROUP_3_TITLE, () {
    final simpleDataStorage = <String, dynamic>{};
    final testMiddleware = TestWireMiddleware(simpleDataStorage);

    const KEY_STRING = 'key';
    const DATA_STRING = 'value';
    const FIRST_ERROR_MESSAGE = 'first error';
    const SECOND_ERROR_MESSAGE = 'second error';

    setUp(() async {
      print('> ===========================================================================');
      print('> $GROUP_3_TITLE ');
      print('> ===========================================================================');
      await Wire.purge(withMiddleware: true);
      print('>\t -> add middleware with empty map - <String, dynamic>{}');
      Wire.middleware(testMiddleware);
    });

    test('3.1 Check data present in data container layer after being set', () async {
      print('>\t -> Set value and check WireData return type');
      expect(Wire.data<String>(KEY_STRING).isSet, isFalse);
      expect(Wire.data<String>(KEY_STRING, value: DATA_STRING), isA<WireData<String>>());
      expect(Wire.data<String>(KEY_STRING), isA<WireData<String>>());
      expect(Wire.data(KEY_STRING).isSet, isTrue);
      expect(Wire.data(KEY_STRING).isLocked, isFalse);
      expect(Wire.data(KEY_STRING).value, DATA_STRING);
      print('>\t -> Set value and check WireData return type');
      expect(simpleDataStorage.containsKey(KEY_STRING), isTrue);
      expect(simpleDataStorage[KEY_STRING], DATA_STRING);

      print('>\t -> Remove WireData $KEY_STRING');
      await Wire.data(KEY_STRING).remove();
      expect(Wire.data(KEY_STRING).isSet, isFalse);
      expect(Wire.data(KEY_STRING).value, isNull);
      expect(simpleDataStorage.containsKey(KEY_STRING), isFalse);
    });

    test('3.2 Check generics', () async {
      const key = 'generic_key';
      Wire.data<int>(key, value: 10);
      expect(Wire.data<int>(key).value, 10);
    });

    test('3.3 onError callback', () async {
      const key = 'error_key';
      var isErrorCaught = false;
      final middleware = TestWireMiddleware({});
      middleware.onDataErrorCallback = (error, key, value) {
        isErrorCaught = true;
        print('> onDataErrorCallback = ${isErrorCaught}');
      };
      Wire.middleware(middleware);
      Wire.data(key).subscribe((value) async {
        throw Exception('Test Error');
      });
      await Wire.data(key).refresh();
      print('> await data refresh - isErrorCaught = ${isErrorCaught}');
      expect(isErrorCaught, isTrue);
    });

    test('3.4 listener execution modes', () async {
      const key = 'execution_mode_key';
      final wireData = Wire.data<int>(key);
      var parallelCount = 0;

      wireData.listenersExecutionMode = WireDataListenersExecutionMode.PARALLEL;
      wireData.subscribe((value) async {
        await Future.delayed(const Duration(milliseconds: 10));
        parallelCount++;
      });
      wireData.subscribe((value) async {
        parallelCount++;
      });

      await wireData.refresh();
      expect(parallelCount, 2);
    });

    test('3.5 async unsubscribe', () async {
      const key = 'unsubscribe_key';
      final wireData = Wire.data<int>(key);
      var listener1CallCount = 0;
      var listener2CallCount = 0;

      Future<void> listener1(Object? value) async {
        listener1CallCount++;
      }

      Future<void> listener2(Object? value) async {
        listener2CallCount++;
      }

      wireData.subscribe(listener1);
      wireData.subscribe(listener2);

      // First refresh, both should be called
      await wireData.refresh(1);
      expect(listener1CallCount, 1);
      expect(listener2CallCount, 1);

      // Unsubscribe listener1
      await wireData.unsubscribe(listener: listener1);

      // Second refresh, only listener2 should be called again
      await wireData.refresh(2);
      expect(listener1CallCount, 1, reason: 'Unsubscribed listener should not be called again');
      expect(listener2CallCount, 2, reason: 'Subscribed listener should still be called');
    });

    test('3.6 Listeners receive all intermediate values', () async {
      const key = 'intermediate_values_key';
      final wireData = Wire.data(key);
      final receivedValues = <dynamic>[];
      wireData.subscribe((value) async => receivedValues.add(value));

      final valuesToSet = [1, {'a': 1}, [2, 3], 5];
      for (final value in valuesToSet) {
        Wire.data(key, value: value);
      }
      await Future.delayed(Duration.zero);

      expect(receivedValues, valuesToSet);
    });

    test('3.7 Immediate unsubscribe prevents the pending listener call', () async {
      const key = 'immediate_unsubscribe_key';
      final wireData = Wire.data<int>(key);
      var listenerCallCount = 0;

      Future<void> listener(Object? value) async => listenerCallCount++;
      wireData.listenersExecutionMode = WireDataListenersExecutionMode.PARALLEL;
      wireData.subscribe(listener);

      Wire.data<int>(key, value: 1);
      await wireData.unsubscribe(listener: listener, immediate: true);
      await Future.delayed(Duration.zero);

      expect(wireData.hasListener(listener), isFalse);
      expect(listenerCallCount, 0);
    });

    test('3.8 SEQUENTIAL mode continues after errors and reports each one', () async {
      const key = 'sequential_error_key';
      final errors = <dynamic>[];
      final middleware = TestWireMiddleware({});
      middleware.onDataErrorCallback = (error, key, value) => errors.add(error);
      Wire.middleware(middleware);

      final wireData = Wire.data<int>(key);
      var lastListenerCallCount = 0;
      wireData.subscribe((value) async => throw Exception(FIRST_ERROR_MESSAGE));
      wireData.subscribe((value) async => throw Exception(SECOND_ERROR_MESSAGE));
      wireData.subscribe((value) async => lastListenerCallCount++);

      await wireData.refresh(1);

      expect(lastListenerCallCount, 1);
      expect(errors.length, 2);
    });

    test('3.9 PARALLEL mode reports each rejection while all listeners run', () async {
      const key = 'parallel_error_key';
      final errors = <dynamic>[];
      final middleware = TestWireMiddleware({});
      middleware.onDataErrorCallback = (error, key, value) => errors.add(error);
      Wire.middleware(middleware);

      final wireData = Wire.data<int>(key);
      wireData.listenersExecutionMode = WireDataListenersExecutionMode.PARALLEL;
      var lastListenerCallCount = 0;
      wireData.subscribe((value) async => throw Exception(FIRST_ERROR_MESSAGE));
      wireData.subscribe((value) async => throw Exception(SECOND_ERROR_MESSAGE));
      wireData.subscribe((value) async => lastListenerCallCount++);

      await wireData.refresh(1);

      expect(lastListenerCallCount, 1);
      expect(errors.length, 2);
    });
  });

  group(GROUP_4_TITLE, () {
    const DATA_KEY = 'DATA_KEY';

    final data_lockToken_one = WireDataLockToken();
    final data_lockToken_two = WireDataLockToken();

    setUp(() async {
      print('> ===========================================================================');
      print('> $GROUP_4_TITLE ');
      print('> ===========================================================================');
      await Wire.purge(withMiddleware: true);

      Wire.data<String>(DATA_KEY).subscribe((value) async {
        print('> $DATA_KEY -> updated: $value');
      });
      print('>\t set initial value and lock');
      Wire.data(DATA_KEY, value: 'initial value');
      Wire.data(DATA_KEY).lock(data_lockToken_one);
    });

    test('4.1 Lock data with token', () async {
      expect(Wire.data(DATA_KEY).isLocked, isTrue);
      expect(Wire.data(DATA_KEY).unlock(data_lockToken_one), isTrue);
      expect(Wire.data(DATA_KEY).isLocked, isFalse);

      Wire.data(DATA_KEY, value: 'can be changed');
      print('>\t Wire.data(DATA_KEY).lock(data_lockToken_one)');
      expect(Wire.data(DATA_KEY).lock(data_lockToken_one), isTrue);
      print('>\t Wire.data(DATA_KEY, value: cant be changed)');
      expect(() => Wire.data(DATA_KEY, value: 'cant be changed'), throwsA(isA<Exception>()));

      expect(Wire.data(DATA_KEY).lock(data_lockToken_one), isTrue);
      expect(Wire.data(DATA_KEY).lock(data_lockToken_one), isTrue);
      expect(Wire.data(DATA_KEY).lock(data_lockToken_two), isFalse);
    });
  });

  group(GROUP_5_TITLE, () {
    const DATA_KEY_USER_VO = 'dataKeyUserVO';
    const GET__USER_FULL_NAME = 'getUserFullName';

    final UserVO dataUserVO = {'firstName': 'Wires', 'lastName': 'Ware'};
    // ignore: avoid_dynamic_calls
    String nameFormatter(userVO) => '${userVO['firstName']} ${userVO['lastName']}';

    setUp(() async {
      print('> ===========================================================================');
      print('> $GROUP_5_TITLE ');
      print('> ===========================================================================');
      await Wire.purge(withMiddleware: true);

      Wire.data<UserVO>(DATA_KEY_USER_VO, value: dataUserVO).subscribe((value) async {
        print('> $DATA_KEY_USER_VO -> updated: $value');
      });

      String wireDataGetter(WireData<dynamic> that) {
        final wireData = Wire.data<UserVO>(DATA_KEY_USER_VO);
        final userVO = wireData.value!;
        print('> $GET__USER_FULL_NAME -> get: ${that.key} isSet ${that.isSet}');
        wireData.subscribe(that.refresh);
        return nameFormatter(userVO);
      }

      Wire.data<String>(GET__USER_FULL_NAME, getter: wireDataGetter);
    });

    test('5.1 Getter', () {
      print('>\t Wire.data(GET__USER_FULL_NAME).isLocked');
      expect(() => Wire.data<String>(GET__USER_FULL_NAME).subscribe((value) async {}), throwsA(isA<Exception>()));
      expect(Wire.data<String>(GET__USER_FULL_NAME).isLocked, isTrue);
      expect(Wire.data<String>(GET__USER_FULL_NAME).isGetter, isTrue);
      expect(Wire.data<String>(GET__USER_FULL_NAME).value, equals(nameFormatter(dataUserVO)));

      final wireData = Wire.data<UserVO>(DATA_KEY_USER_VO);
      final userVO = wireData.value!;
      userVO['lastName'] = 'Cores';
      Wire.data<UserVO>(DATA_KEY_USER_VO, value: userVO);

      expect(Wire.data<String>(GET__USER_FULL_NAME).value, equals('${dataUserVO['firstName']} Cores'));
      expect(() => Wire.data<String>(GET__USER_FULL_NAME, value: 'new value'), throwsA(isA<Exception>()));
    });
  });

  group(GROUP_6_TITLE, () {
    const SIGNAL_CHAIN_EXECUTION = 'signal_chain_execution';
    final scope1 = StringBuffer();
    final scope2 = StringBuffer();

    setUp(() {
      print('> ===========================================================================');
      print('> $GROUP_6_TITLE');
      print('> ===========================================================================');
      Wire.addMany(scope1, {SIGNAL_CHAIN_EXECUTION: (input, __) => ChainFirstCommand(input as String).execute().then((output) => ChainSecondCommand(output).execute())});
      Wire.add(scope2, SIGNAL_CHAIN_EXECUTION, (payload, wireId) async {
        prints('> scope2 -> signal "$SIGNAL_CHAIN_EXECUTION" processing, return nothing');
      });
      Wire.add(scope2, SIGNAL_CHAIN_EXECUTION, (payload, wireId) async {
        prints('> scope2 -> signal "$SIGNAL_CHAIN_EXECUTION" single execution');
      }, replies: 1);
    });

    test('6.1 Chain execution of sent signal', () async {
      final results = await Wire.send(SIGNAL_CHAIN_EXECUTION, payload: 'Test');
      print('>\t Wire: number of signals $SIGNAL_CHAIN_EXECUTION: ${Wire.get(signal: SIGNAL_CHAIN_EXECUTION).length}');
      expect(Wire.get(signal: SIGNAL_CHAIN_EXECUTION).length, 2);
      print('>\t WireSendResults.signalHasNoSubscribers = ${results.signalHasNoSubscribers}');
      expect(results.signalHasNoSubscribers, isFalse);
      print('>\t WireSendResults.list.length = ${results.list.length}');
      expect(results.list.length, 1);
    });

    test('6.2 Signal is not processed once replies counter reaches zero', () async {
      const signal = 'race_condition_signal';
      var callCount = 0;
      await Wire.add(
        Object(),
        signal,
        (_, __) async {
          callCount++;
          // Re-sending during execution must not re-trigger an exhausted wire.
          final recursive = await Wire.send(signal);
          expect(recursive.signalHasNoSubscribers, isTrue);
          expect(callCount, 1);
        },
        replies: 1,
      );

      // First send consumes the single reply (counter: 1 -> 0).
      await Wire.send(signal);
      expect(callCount, 1,
          reason: 'the single reply must be processed exactly once');
      expect(Wire.get(signal: signal), isEmpty,
          reason: 'exhausted wire must be removed from the communication layer');

      // Counter is now zero: a follow-up send must NOT process the signal.
      final second = await Wire.send(signal);
      expect(callCount, 1, reason: 'handler must not run when replies counter is zero');
      expect(second.signalHasNoSubscribers, isTrue);
      expect(second.list, isEmpty);
    });
  });

  group(GROUP_7_TITLE, () {
    setUp(() async => Wire.purge(withMiddleware: true));

    test('7.1 Remove applies signal and scope filters together', () async {
      const signal = 'remove_scope_signal';
      final scopeA = Object();
      final scopeB = Object();
      await Wire.add(scopeA, signal, (_, __) async {});
      await Wire.add(scopeB, signal, (_, __) async {});

      expect(await Wire.remove(signal: signal, scope: scopeA), isTrue);
      expect(Wire.get(signal: signal).length, 1);
      expect(Wire.get(signal: signal).first.scope, same(scopeB));

      expect(await Wire.remove(signal: signal, scope: scopeA), isFalse);
      expect(Wire.get(signal: signal).length, 1);
    });

    test('7.2 Middleware onSend receives the scope', () async {
      final middleware = TestWireMiddleware({});
      Wire.middleware(middleware);
      final scope = Object();
      await Wire.add(scope, 'scope_send_signal', (_, __) async {});

      await Wire.send('scope_send_signal', payload: 'payload', scope: scope);

      expect(middleware.sentScopes.any((sent) => identical(sent, scope)), isTrue);
    });

    test('7.3 Reset calls middleware onReset', () async {
      final middleware = TestWireMiddleware({});
      Wire.middleware(middleware);
      Wire.data('reset_key', value: 'value');

      await Wire.data('reset_key').reset();

      expect(middleware.resetCount, 1);
    });

    test('7.4 Reset works when middleware does not override onReset', () async {
      Wire.middleware(NoResetMiddleware());
      Wire.data('no_reset_key', value: 'value');

      await expectLater(Wire.data('no_reset_key').reset(), completes);
    });
  });

  group(GROUP_8_TITLE, () {
    const DUPLICATE_LOOKUP_SIGNAL = 'duplicate_lookup';

    setUp(() async => Wire.purge(withMiddleware: true));

    test('8.1 get(wireId:) returns the matching wire', () async {
      final scope = Object();
      final wire = await Wire.add(scope, 'get_wire_id', (_, __) async {});

      expect(Wire.get(wireId: wire.id), [wire]);
    });

    test('8.2 Combining criteria accumulates duplicates', () async {
      final scope = Object();
      await Wire.add(scope, DUPLICATE_LOOKUP_SIGNAL, (_, __) async {});

      expect(Wire.get(signal: DUPLICATE_LOOKUP_SIGNAL, scope: scope).length, 2);
    });

    test('8.3 errorsString lists every reported error', () async {
      const signal = 'errors_string_signal';
      await Wire.add(Object(), signal, (_, __) async => throw Exception('first'));
      await Wire.add(Object(), signal, (_, __) async => throw Exception('second'));

      final results = await Wire.send(signal);

      expect(results.errors.length, 2);
      expect(results.errorsString, contains('first'));
      expect(results.errorsString, contains('second'));
    });
  });

  group(GROUP_9_TITLE, () {
    setUp(() async => Wire.purge(withMiddleware: true));

    test('9.1 Missing data fails with a typed exception', () async {
      final component = TestWireDataComponent();

      await expectLater(component.get('absent_key'), throwsA(isA<Exception>()));
      await expectLater(
        component.get('absent_key'),
        throwsA(predicate((e) => e.toString().contains('Error: missing data on key - absent_key'))),
      );
    });

    test('9.2 update refreshes with the supplied value', () async {
      const key = 'utility_update_key';
      final component = TestWireDataComponent();
      final received = <int?>[];
      Wire.data<int>(key).subscribe((value) async => received.add(value));

      component.update<int>(key, data: 1);
      component.update<int>(key);
      await Future.delayed(Duration.zero);

      expect(received, [1, null]);
    });

    test('9.3 Database service is asynchronous and tracks keys', () async {
      final service = TestDatabaseService();

      expect(await service.exist('key'), isFalse);
      await service.save('key', 'value');
      expect(await service.exist('key'), isTrue);
      expect(await service.retrieve('key'), 'value');
      await service.delete('key');
      expect(await service.exist('key'), isFalse);
    });

    test('9.4 Database mixin stringifies values and deletes only existing keys', () async {
      final component = TestDatabaseComponent(TestDatabaseService());

      await component.persist('object', {'a': 1});
      expect(await component.retrieve('object'), '{"a":1}');
      await component.delete('object');
      expect(await component.retrieve('object'), isNull);
      await component.delete('absent');
    });

    test('9.5 whenReady resolves for available keys and rejects for missing ones', () async {
      Wire.data<int>('ready_key', value: 7);

      final ready = TestReadyCommand(['ready_key']);
      expect((await ready.whenReady)['ready_key'], 7);

      final missing = TestReadyCommand(['absent_key']);
      await expectLater(missing.whenReady, throwsA(isA<Exception>()));
    });
  });
}

class TestWireDataComponent with WireMixinWithWireData {}

class TestDatabaseService extends WireDatabaseServiceAbstract {
  final _storage = <String, dynamic>{};

  @override
  Future<bool> init([String? key]) async => true;

  @override
  Future<bool> exist(String key) async => _storage.containsKey(key);

  @override
  Future<dynamic> retrieve(String key) async => _storage[key];

  @override
  Future<void> save(String key, dynamic data) async => _storage[key] = data;

  @override
  Future<void> delete(String key) async => _storage.remove(key);
}

class TestDatabaseComponent with WireMixinWithDatabase {
  TestDatabaseComponent(WireDatabaseServiceAbstract service) {
    databaseService = service;
  }
}

class TestReadyCommand extends WireCommandWithRequiredData<int> {
  TestReadyCommand(List<String> keys) : super(requiredDataKeys: keys);

  @override
  Future<int?> execute() async => null;
}

class NoResetMiddleware extends WireMiddleware {
  @override
  Future<void> onAdd(Wire<dynamic> wire) async {}

  @override
  Future<void> onSend(String signal, [Object? payload, Object? scope]) async {}

  @override
  Future<void> onRemove(String signal, [Object? scope, WireListener<dynamic>? listener]) async {}

  @override
  Future<void> onData(String key, dynamic prevValue, dynamic nextValue) async {}

  @override
  Future<void> onDataError(dynamic error, String key, dynamic value) async {}
}

class PutFindTestObject {}

class ChainFirstCommand extends WireCommandWithWireData<String> {
  ChainFirstCommand(this.value);
  final String value;
  @override
  Future<String> execute() async {
    return '$value | First Command';
  }
}

class ChainSecondCommand extends WireCommandWithWireData<String> {
  ChainSecondCommand(this.value);
  final String value;
  @override
  Future<String> execute() async {
    return '$value | Second Command';
  }
}
