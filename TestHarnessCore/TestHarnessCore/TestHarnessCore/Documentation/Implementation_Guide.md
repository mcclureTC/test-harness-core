# Implementation Guide

How to use TestHarnessCore 0.1.0 in TF1140 tests.

- [1. Setting up](#1-setting-up)
- [2. Conventions](#2-conventions)
- [3. Comparing values](#3-comparing-values)
- [4. Comparing byte regions](#4-comparing-byte-regions)
- [5. Waiting in scans](#5-waiting-in-scans)
- [6. Errored and skipped](#6-errored-and-skipped)
- [7. Patterns](#7-patterns)
- [8. Things that will catch you out](#8-things-that-will-catch-you-out)

---

## 1. Setting up

A test project references three things: the code under test, `Tc3_PlcTestFramework`
(TF1140), and `TestHarnessCore`. Tests are TF1140 tests:

```iecst
{ attribute 'Name'     := 'the clamp releases when the sensor faults' }
{ attribute 'Category' := 'Clamp/Unit' }
{ attribute 'Timeout'  := 't#5s' }
FUNCTION_BLOCK TEST_ClampReleasesOnSensorFault EXTENDS FB_TestCaseBase
```

Declare each instance in `MAIN`, and call `Tc3_PlcTestFramework.F_CallTestController()`
every cycle. TestHarnessCore adds no registration of its own.

## 2. Conventions

- **Test function blocks start with `TEST_`.** Nothing else does.
- **Every argument is named**: `AssertEqual(anyActual := _Count, anyExpected := _ExpectedCount, sMessage := …)`,
  `TestValueCompare(Expected := …, Actual := …)`. A parameter that is renamed or
  reordered then fails to compile instead of passing a swapped value. IEC operators
  and standard string functions (`ABS`, `CONCAT`, `LEN`, `FIND`) are the exception.
- **Names** follow the [naming conventions](https://mccluretc.github.io/GettingStarted/naming-conventions/):
  PascalCase, no prefix on function blocks and functions, `_` before private fields.
  Name step constants `Phase…` or `Step…`; `Step` alone is a keyword.

## 3. Comparing values

```iecst
_Comparison := TestValueCompare(Expected := _ExpectedResult, Actual := _ActualResult);
Assert(bCondition := _Comparison.IsEqual, sMessage := _Comparison.Diagnostic);
```

`ST_CompareResult` carries `IsEqual`, `Kind` (`E_FailureKind`), `Diagnostic` (one line,
values shortened to fit 255 characters) and `Expected` and `Actual` in full.

The rules are TF1140's, so moving a check between `TestValueCompare` and TF1140's
`AssertEqual` never changes its verdict:

| Values | Rule | Kind when unequal |
|---|---|---|
| Different type classes | Never equal: `INT#5` against `DINT#5` fails | `TypeMismatch`, both types named |
| Strings | By content; declared capacity ignored; WSTRING compared as WSTRING | `ValueMismatch` |
| Floats (REAL, LREAL) | Bit for bit, as TF1140 does: exact, except that 0.0 and -0.0 differ and a NaN equals an identical NaN; no hidden epsilon, and never a floating-point comparison, so a NaN cannot stop the PLC | `ValueMismatch` |
| Integers | By value | `ValueMismatch` |
| Structs, arrays, enums, times | Size, then bytes; the message names the first differing byte | `TypeMismatch` for a size difference, else `ValueMismatch` |

Where it beats `AssertEqual` is the message. TF1140 prints a struct or an array as
nothing and rounds an LREAL for display, so 0.1 + 0.2 and 0.3 both print as 3.0e-1.
`TestValueCompare` renders structs as bytes, and adds the bytes of two floats whose
rendered texts match.

For floats with a tolerance, use TF1140's `AssertAbsEqual` or `AssertRelEqual`.

`ANY` binds only to an addressable variable: pass variables, not literals,
properties or expressions.

## 4. Comparing byte regions

```iecst
_Comparison := TestBufferCompare(Expected := ADR(_ExpectedFrame), ExpectedLength := SIZEOF(_ExpectedFrame),
                                 Actual := _Received, ActualLength := _ReceivedLength);
Assert(bCondition := _Comparison.IsEqual, sMessage := _Comparison.Diagnostic);
```

Lengths are compared first (`SizeMismatch`), then each byte (`differs at byte 3:
expected 16#04, actual 16#FF`). A null pointer is `Environment`: nothing was compared.

## 5. Waiting in scans

`TestWait` bounds a wait by a number of calls to `Poll`, one per scan:

```iecst
IF _HomingWait.Poll(Condition := _Axis.IsHomed, Cycles := 500, StepLabel := 'Homing') THEN
    IncStep();
ELSIF _HomingWait.HasExpired THEN
    Assert(bCondition := FALSE, sMessage := _HomingWait.Message);   // 'Homing: timed out after 500 cycles'
END_IF
```

- `Poll` is TRUE once `Condition` holds. Each call with `Condition` FALSE counts one
  cycle; after `Cycles` of them the wait has expired and stays expired until `Reset()`.
- `Cycles := 0` expires on the first unmet poll. A wait always has a bound.
- Scans give the same answer on every run; wall clock does not. Keep TF1140's
  `Timeout` attribute as the backstop, set above the longest wait.
- Use one instance per wait, and `Reset()` it at the start of the test, so a re-run in
  Fast Mode starts fresh.

## 6. Errored and skipped

TF1140 knows pass and fail. The prefixes let a reader, or a CI step, tell more:

```iecst
Assert(bCondition := FALSE, sMessage := TestErroredMessage(Reason := 'no EL7041 at slot 3'));
```

- **Errored** means the code under test was never exercised: missing hardware, an
  unset parameter, an absent fixture. A failure means the code was shown to be wrong.
- **Skipped** is for absence only the running test can detect. For targets that never
  have the hardware, select tests by category instead (`--run` with a category path).

## 7. Patterns

**Observe, release, then assert.** After a failed TF1140 assertion the rest of that
cycle's code still runs, but the body is not called again, and `CleanUp` runs once
(after a pass, a failure or a timeout) with its return value ignored. So a test that holds hardware records what it needs, releases the
hardware over as many scans as it takes, and only then asserts. A failure seen while
holding is stored and reported after the release. `CleanUp` issues the stop for the
case where TF1140's own timeout fires first.

**Setup as steps, not preparations.** A TF1140 preparation that never succeeds hangs
the run: the test's timeout does not apply to it. Set up in the first steps of the test, and bound any wait with
`TestWait`.

**Set your own starting point.** CI runs in restart mode, but Fast Mode and stayInRun
keep a test's state between runs. Reset what the test uses at its first step. In
restart mode TwinCAT restarts before every test, so only `PERSISTENT` data carries
from one test to the next.

**Doubles implement the code's own interfaces**, and must be able to refuse. Inject
the clock for timing logic; keep real-time waits for hardware.

## 8. Things that will catch you out

- **A struct with padding compares its padding.** Assigning a struct copies its
  padding along with its fields, so a struct returned by a function carries whatever
  was on the stack, even when you store it in an initialised variable. Two structs
  with every field equal then fail with "differs at byte N", where N is past the last
  field. Compare a padded struct field by field; compare it whole only when it has no
  padding. (Found in the first examples run: `ST_ScaleResult`, an LREAL and two BOOLs,
  differed at byte 10.)
- **LINT and ULINT beyond 2^53** lose precision in `TestValueAsLReal`, so two such
  values can compare equal when they are not.
- **Messages are 255 characters.** `Diagnostic` shortens each value to fit; the full
  values are in `Expected` and `Actual`.
- **`TestWait` counts calls, not scans.** Call `Poll` exactly once per scan.
