# Wire parity contract — `wire_ts` ↔ `wire_dart`

Status: **target contract**. This file describes the behavior both libraries must converge on.
Items marked `open` in the gap matrix are not implemented yet; do not read them as current behavior.

This document is duplicated verbatim in both repositories:

- `wire_ts/PARITY.md` (TypeScript / JavaScript)
- `wire_dart/PARITY.md` (Dart / Flutter)

Any change to this contract requires a PR in **both** repositories.

## 1. Rules

1. Behavior is shared; syntax is not. Public names follow the canonical spelling defined below.
2. A fix or feature added to one library must be ported to the other in the same theme.
3. Language-idiomatic differences are allowed only when listed in section 3.
4. Every theme is validated with both toolchains: `npx vitest run && npm run build` (TS),
   `dart analyze && dart test` (Dart).
5. `WireViewerMiddleware` and the external `wire_viewer` package are **in development** in both
   libraries and are not part of the stable contract.

## 2. Shared behavior contract (target)

### 2.1 Registration and identity

- A `Wire` is inert until it is attached; registration happens through `add`/`addMany`.
- `add` notifies middleware `onAdd` **before** attaching the wire.
- Wire ids are monotonically increasing integers and are not reset by `purge`.
- Attaching a wire with an already-known id fails with error `WR:1001`.
- Duplicate middleware registration fails with `WR:2001`.
- `addMany(scope, map)` registers every signal in the map. Canonical method name: **`addMany`**.
- Lookups may be combined by signal, scope, listener, and wire id. Canonical lookup name:
  **`getByWireId`**. Combining criteria accumulates results and can return duplicates.
- `remove({signal, scope, listener})` applies all supplied filters (signal > scope > listener
  precedence). A removal is successful only if at least one wire was actually removed.
- `detach` removes by signal + scope and deliberately ignores the listener.
- `purge(withMiddleware)` clears wires, then data, then optionally middleware.

### 2.2 Sending and replies

- `send(signal, payload, scope)` notifies middleware `onSend` **before** transferring, including
  the `scope` argument, then invokes matching listeners sequentially in registration order.
- An optional `scope` filters wires by object identity.
- Listener return values that are not null/undefined are collected into the results list.
- A throwing listener does **not** stop the chain; its error is captured as a `WireSendError`
  with code `WR:3006`.
- `replies = 0` means unlimited. When `replies > 0`, the wire is unregistered from the lookup
  maps **before** its listener runs on the last reply, so a handler that re-sends the same
  signal cannot re-trigger itself. The exhausted wire is cleared after transfer.
- `signalHasNoSubscribers` is computed once after the send as "the signal is no longer
  registered", not from the last wire's counter.

### 2.3 Results and errors

- `WireSendResults` exposes `list`, `hasError`, `errors`, `errorsString`,
  and `signalHasNoSubscribers` in both libraries.
- Error codes are shared: `WR:1001`, `WR:2001`, `WR:3000`, `WR:3001`, `WR:3003`, `WR:3004`,
  `WR:3005`, `WR:3006`, `WR:4001`, `WR:4002`.
- Missing data raises a typed error (`Error` in TS, `Exception` in Dart) with the same message.
- `WireValueFunction` is a value producer: it receives the previous value and returns the next one.

### 2.4 `WireData`

- `Wire.data(key)` always returns a `WireData` instance. A null/undefined `value` argument is a
  no-op; use `remove()` to clear.
- `isSet` distinguishes "never set" from "removed".
- Locks use identity comparison via `WireDataLockToken.equal`. A getter auto-locks its data;
  subscribing to or unsubscribing from a getter fails with `WR:3005`; combining a getter with a
  value fails with `WR:3004`.
- Every value assignment triggers its own refresh, so rapid successive writes deliver every
  intermediate value in order.
- `refresh(value)` notifies listeners with the given value; omitting the argument in Dart uses
  the stored value, while an explicit null is delivered as null. TS always takes the value.
- Listeners are snapshotted before traversal. Unsubscribing mid-refresh prevents a pending
  invocation.
- `listenersExecutionMode` defaults to `SEQUENTIAL` and can be set per instance.
  - `SEQUENTIAL`: await each listener in turn; an error is reported to `onDataError` and the
    loop continues.
  - `PARALLEL`: run all listeners, report every error individually to `onDataError`.
- `unsubscribe(listener, immediate = false)`: by default wait for in-flight refreshes before
  removing; `immediate: true` removes at once. Omitting the listener clears all listeners.
- `reset()` clears the value, notifies middleware, and refreshes listeners with the cleared value.
- `remove(clean = false)` resets, clears the refresh queue, drops the lock and callbacks, and
  removes the instance from the container. `clean: true` bypasses the lock guardian.

### 2.5 Middleware

Hooks: `onAdd`, `onSend`, `onRemove`, `onData`, `onDataError`, `onReset`.

- `onReset` is optional. If an implementation does not provide it, reset falls back to
  `onData(key, previousValue, undefined)`. An empty default body is acceptable in Dart.
- Middleware is invoked sequentially in registration order.
- Notification failures must not corrupt library state.

### 2.6 Commands, data mixins, and storage

- Command and data-mixin utilities exist in both libraries with equivalent semantics:
  `has`, `hasNot`, `get`, `getMany`, `update`, `reset`, `remove`, `whenReady`.
- `update(key, data, refresh)` writes the value, or refreshes with the given value when no data
  is supplied.
- The database service contract is fully asynchronous in both libraries:
  `init`, `exist`, `retrieve`, `save`, `delete`. Values are persisted as JSON strings.
- `delete` only removes an existing key.

## 3. Intentional language differences

These are **not** defects and must not be "fixed":

| Concern | TypeScript | Dart |
|---|---|---|
| Calling convention | positional / optional positional args | named optional args |
| Async type | `Promise<T>` | `Future<T>` |
| Type model | `interface` / `type` / `I*` naming | generic classes, `typedef`, abstract classes, mixins |
| Nullability | `T \| null \| undefined` | `T?` |
| Listener storage | `Array` | `Set` |
| Parallel refresh | `Promise.allSettled` | `Future.wait` of guarded `Future.microtask`s |
| Error class | `Error` | `Exception` / `StateError` (message text identical) |
| Type-name keying | `instance.constructor.name` | `instance.runtimeType.toString()` |
| Debug logging | stripped from published bundle | emitted at runtime |
| Viewer middleware | absent | internal, in development |

Unresolved differences belong in the gap matrix, not in this table.

## 4. Gap matrix

Status: `decided — open` means the target is agreed but not implemented; `open` means the target
itself still needs a decision.

| ID | Area | wire_ts now | wire_dart now | Target / decision | Status | Theme |
|---|---|---|---|---|---|---|
| G1 | Replies handler removal | remove after handler | remove before handler (race fix) | backport race fix to TS + test | implemented — pending merge | 2 |
| G2 | `signalHasNoSubscribers` | last wire's counter | `!hasSignal()` after send | use Dart semantics in TS | implemented — pending merge | 2 |
| G3 | `remove(signal + scope)` | scope forwarded | scope ignored | forward scope in Dart | implemented — pending merge | 2 |
| G4 | False-positive remove result | `.length > 0` of bools | `.isNotEmpty` of bools | report success only if a wire was removed | implemented — pending merge | 2 |
| G5 | Reset notification | `onData(key, prev, undefined)` | dedicated `onReset` | optional `onReset` in TS with `onData` fallback; no-op default in Dart | implemented — pending merge | 2 |
| G6 | Middleware `onSend` scope | dropped | dropped | forward scope in both | implemented — pending merge | 2 |
| G7 | SEQUENTIAL listener error | continues, reports each | aborts on first | fix Dart + test | implemented — pending merge | 3 |
| G8 | Intermediate values / immediate unsubscribe | implemented + tested | implemented, untested | add Dart tests | implemented — pending merge | 3 |
| G9 | PARALLEL error forwarding | tested | partially tested | add Dart + TS tests | implemented — pending merge | 3 |
| G10 | Hidden public types | enum, `WireDataOnError`, `WireDataValue`, `IWireWithWhenReady` not exported | exported | export in TS | implemented — pending merge | 4 |
| G11 | `numberOfListeners` | class only, not in interface | class only | add to TS interface; document both | implemented — pending merge | 4 |
| G12 | `WireValueFunction` return type | `void` (wrong) | `T?` | fix TS to return `WireDataValue<T>` | implemented — pending merge | 4 |
| G13 | `WireSendResults.errorsString` | missing | present | add to TS + test | implemented — pending merge | 4 |
| G14 | Naming | `many` / `getByWID` | `addMany` / `getByWireId` | only `addMany` / `getByWireId` in both; remove TS names, no aliases | implemented — pending merge | 4 |
| G15 | WR:5001 | n/a | declared, unused | remove the unused constant | implemented — pending merge | 4 |
| G16 | `WireMixinWithWireData.update` | `refresh(data)` | `refresh()` | align Dart + test | implemented — pending merge | 5 |
| G17 | Missing-data error | string reject | string error | typed `Error` / `Exception`, same message | implemented — pending merge | 5 |
| G18 | Database service shape | abstract service with no implementation | mixed sync/async | make Dart fully async; keep TS service abstract with no implementation | implemented — pending merge | 5 |
| G19 | Readiness naming | `whenReady` getter | `whenRequiredDataReady` field | single name `whenReady`; test missing-key case | implemented — pending merge | 5 |
| G20 | Utility-layer tests | none | none | add in both | implemented — pending merge | 5 |
| G21 | README accuracy | stale signatures | current | rewrite TS README, cross-link both | implemented — pending merge | 6 |
| G22 | In-development notes | absent | present for viewer | document in both | implemented — pending merge | 6 |
| G23 | Error-code table | absent | partial | shared table in both READMEs | implemented — pending merge | 6 |
| G24 | UML / terminology | no diagram | canonical `.puml` | add TS diagram; extend Dart diagram with utilities; regenerate both | implemented — pending merge | 7 |
| G25 | Test parity map | n/a | n/a | add mapping table (theme 8) | implemented — pending merge | 8 |

## 5. Decision log

| ID | Decision | Date |
|---|---|---|
| G5 | Optional `onReset` in TS with `onData` fallback; no-op default in Dart | 2026-11-27 |
| G14 | Keep only `addMany` / `getByWireId`; remove TS `many` / `getByWID`, no aliases | 2026-11-29 |
| G17 | Typed `Error` (TS) / `Exception` (Dart), identical message text | 2026-11-27 |
| G18 | Make the Dart database service fully async; keep TS `WireDatabaseService` abstract with no implementation | 2026-11-27, revised 2026-12-01 |
| G19 | Use `whenReady` in both; rename Dart's `whenRequiredDataReady` | 2026-12-01 |

## 6. Test parity map

Each test file in `wire_ts` has a counterpart in `wire_dart/test/wire_test.dart`:

| TypeScript test | Dart tests | Behavior |
|---|---|---|
| `test/1-subscriptions.test.ts` | group 1 (`1.x`) | send, has, put/find, addMany, remove by scope/listener |
| `test/2-purge-remove.test.ts` | group 2 (`2.x`) | purge and remove |
| `test/3-data-access.test.ts` | `3.1`, `3.2` | data access and generics |
| `test/4-data-lock.test.ts` | `4.1` | lock/unlock tokens |
| `test/5-data-getters.test.ts` | `5.1` | getters |
| `test/6-chain-commands.test.ts` | `6.1` | command chain and reply exhaustion |
| `test/7-data-subscribe.test.ts` | `3.5`, `3.7` | subscribe/unsubscribe, immediate unsubscribe |
| `test/8-data-intermediate-values.test.ts` | `3.6` | intermediate values on rapid writes |
| `test/9-data-listeners-execution-mode.test.ts` | `3.4` | SEQUENTIAL / PARALLEL modes |
| `test/10-robust-error-handling.test.ts` | `3.3`, `3.8`, `3.9` | listener error reporting in both modes |
| `test/11-replies-race-condition.test.ts` | `6.2` | re-sending an exhausted signal |
| `test/12-remove-and-middleware.test.ts` | `7.1`–`7.4` | remove filters, send scope, reset hooks |
| `test/13-public-api.test.ts` | `8.1`–`8.3` | barrel exports, wireId lookup, duplicates, errorsString |
| `test/14-utilities.test.ts` | `9.1`–`9.5` | commands, database, wire-data utilities, readiness |

The Dart viewer middleware is in development and has no TypeScript counterpart.

## 7. Change process

1. Work in one branch per theme in each repository, based on latest `master`.
2. Update this file in the same PR when behavior or status changes.
3. The user reviews and merges every PR manually.
4. After all themes are merged, bump versions and CHANGELOGs in both repositories.

The detailed execution tracker is `SYNC_TODO.md` at the workspace root, alongside
the `wire_ts` and `wire_dart` repositories.
