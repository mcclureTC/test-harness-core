# Changelog

## 0.1.1 — 2026-12-04

Fixes from a trial on TwinCAT 3.1.4026 with TF1140 2.0.6. It compared
`TestValueCompare` with TF1140's `AssertEqual` over 27 pairs of values, and broke
the library in 11 small ways to check that the Verifier notices. Both now pass in
full.

### Results that can change when you upgrade

- **Floats compare bit for bit**, as TF1140's `AssertEqual` does. 0.0 and -0.0 are
  now unequal, and a NaN equals an identical NaN. Before this, comparing a NaN raised
  an FPU exception that stopped the PLC.

### Added

- `TestValueNonFiniteName`: `NaN`, `Inf` or `-Inf` for a float that is not finite, from
  its bits, so the value can be named without a floating-point operation.
- Verifier: `TEST_CompareFloatsBitForBit` (12 tests).
- Verifier: regression checks under `Trial`, off by default. `INCLUDE_TRIAL_TK01` runs
  27 comparisons of `TestValueCompare` against TF1140's `AssertEqual`; `INCLUDE_TRIAL`
  runs `TestWait` timing and rig-safety checks against a simulated valve. Rerun them
  after upgrading TF1140; `MAIN` lists the expected results.

### Changed

- Verifier: three existing tests gained a case each, for faults that fault injection
  showed went unnoticed: a difference in the last byte, for `TestValueCompare` and
  for `TestBufferCompare`, and WSTRINGs that differ only in characters STRING cannot
  hold. The Verifier now catches all 11 injected faults.
- `TestWait`: the comment on `Poll` said `Cycles` was the most calls allowed with the
  condition FALSE, which was one too many. It now says the wait expires on the
  `Cycles`-th such call. Behaviour unchanged.
- `F_GetVersion` returns 0.1.1.

## 0.1.0 — 2026-12-03

TestHarnessCore becomes a small library alongside Beckhoff's TF1140 test framework.
Every test is now a TF1140 test; TestHarnessCore supplies comparisons, a bounded
wait and message prefixes that the test passes to TF1140's `Assert` and `Succeed`.
It references no TF1140 type.

### Results that can change when you upgrade

- **`TestValueCompare` checks types first.** Two values of different type classes are
  a `TypeMismatch`, as in TF1140's `AssertEqual`: `INT#5` against `DINT#5` no longer
  compares equal. The message names both types: `type mismatch: expected INT, actual DINT`.
- **STRING against WSTRING** is a `TypeMismatch`. It used to compare the text.
- **A float near miss** names TF1140's `AssertAbsEqual` and `AssertRelEqual` instead of
  the removed `AssertNear` and `AssertWithin`.
- **Two floats that render the same** (for example 0.1 + 0.2 and 0.3) now show their
  bytes in `Expected`, `Actual` and the message, so the difference is visible.

### Added

- `TestBufferCompare`: byte-region comparison, length first, then the first differing
  byte. A null pointer is `Environment`.
- `TestWait`: a wait bounded in scans. `Poll(Condition, Cycles, StepLabel)` is TRUE once
  the condition holds; `HasExpired` and `Message` (`Homing: timed out after 500 cycles`)
  once the scans run out.
- `TestErroredMessage` and `TestSkippedMessage`: `ERRORED: ` and `SKIPPED: ` prefixes.
- `TestTypeName` and `TestValueBytes`, used by the messages above.

### Changed

- `TestTimeoutDiagnostic`: the first input is now `StepLabel` (was `Phase`), and the
  label is followed by a colon.
- All library code calls functions with named arguments.
- The Verifier is a TF1140 test project of 11 tests; it needs Tc3_PlcTestFramework.

### Removed

TF1140 now registers, runs, times out, counts and reports tests, so these are gone:
`TestRun`, `TestSuite`, `TestRunner`, `TestRegistry`, `TestArbiter`, `TestJournal`,
`TestVerdict`, `TestRunTally`, `TestDeadline`, `TestStopwatch`, `TestSummaryLine`,
`TestJUnitReporter`, `TestLogReporter`, `TestEventReporter`, `TestReporterFanout`; every
interface (`I_Test`, `I_TestSetup`, `I_TestTeardown`, `I_TestAssertions` and the rest);
`E_PhaseOutcome`, `E_RegistrationFault`, `E_RunOutcome`, `E_RunPhase`, `E_TestStatus`,
`ST_TestBudget`, `ST_TestBudgets`, `ST_TestRunStatus`, `ST_TestSlot`; the
`TestHarnessParameter` list; the EventLogger event class (`ExternalTypes.tmc`); the
`Timeout` and `Aborted` members of `E_FailureKind`; and the `Tc3_EventLogger` and
`Tc3_JsonXml` references.

## 0.0.11 — 2026-09-11

Everything since 0.0.4. Versions 0.0.5 to 0.0.10 were intermediate test builds and
were not released.

### Results that can change when you upgrade

- **The outcome of a run with skipped tests.** "All skipped" is now judged on test
  counts at every level. It used to depend on whether the number of skipped tests
  happened to equal the number of suites. A run with a pass beside skips is now
  always `Passed`; a run in which every test was skipped is now always `Skipped`.
- **A skipped suite with a wiring error is `Errored`.** A registration refused before
  `Skip`, or a skipped suite with no label, is now a framework error, and turns the
  run `Errored`. It used to read `Skipped`.
- **Run banners and run events.** A skipped run prints `RUN SKIPPED` and raises
  `RunSkipped` (Info); an errored run prints `RUN ERRORED` and raises `RunErrored`
  (Error). Both used to be `RUN FAILED` and `RunFailed`, at error severity.

### Fixed

- A skipped suite reached no sink when `Skip` was called before `AddReporter`, and
  was announced before `RunStarted` otherwise. It is now reported when the run
  reaches it, in its place, whatever the wiring order.
- Skipped tests now reach the sinks by name, so the JUnit document lists each one as
  a `<testcase>` with `<skipped/>`. They used to appear only as a count.
- A run-level `ReRun` executed the tests of skipped suites. They now stay skipped,
  and are reported again in the fresh document.
- With narration on, the log reporter names a skipped test `skipped` rather than
  `passed`, and the event reporter raises nothing for it rather than `TestPassed`.

### Added

- Event class `TestHarnessEvents`: `RunSkipped` (12) and `RunErrored` (13), appended
  after the existing eleven. The library's `ExternalTypes.tmc` changed with it.

### Repository

- `.gitignore` now tracks `ExternalTypes.tmc`. It is source; without it a fresh clone
  cannot build the library.

### Verifier

- 111 tests (was 97), suite capacity 130 (was 110). Its run banner now names the
  library version it ran against.
