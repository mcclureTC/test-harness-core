# Maintenance Guide

For whoever changes TestHarnessCore itself.

## 1. Layout

| Path | What it holds |
|---|---|
| `TestHarnessCore/TestHarnessCore/TestHarnessCore` | The library project: `DUTs`, `POUs`, `Version`, `Project Information`, `Documentation` |
| `TestHarnessCore/TestHarnessCore/TestHarnessCoreVerifier` | The library's own TF1140 tests: `Tests/Compare`, `Tests/Render`, `Tests/Wait`, `Tests/Messages`, and `MAIN` |
| `TestHarnessCore.library` | The saved library, committed for people who do not build it |

## 2. Decisions that will look wrong

- **No TF1140 type anywhere in the library.** Every part returns a value; the test
  passes it to TF1140. That keeps the library buildable without TF1140, and keeps a
  TF1140 release from breaking it. Do not add a reference to `Tc3_PlcTestFramework`.
- **No runner.** TF1140 registers, runs, times out, counts and reports tests. 0.0.x's
  runner, suites and reporters were removed in 0.1.0; they remain in the repository
  history.
- **TF1140's equality rules, not our own.** `TestValueCompare` fails a type mismatch
  that 0.0.x let through by value, so a check moved between it and `AssertEqual` never
  changes its verdict. Better messages are fine; different verdicts are not.
- **A size difference outside strings is a `TypeMismatch`.** Two arrays of different
  length are two types. `SizeMismatch` is for `TestBufferCompare`, where the lengths
  are arguments.
- **`TestWait` counts polls, and zero cycles expires at once.** A wait without a bound
  would leave only TF1140's wall-clock timeout, which names no step.
- **Named arguments everywhere**, including calls to Beckhoff library functions whose
  parameter names are documented (`MEMCPY(destAddr :=, srcAddr :=, n :=)`).

## 3. Changing the library

1. Change the code. Keep the header comment of each POU true: it is the API reference.
2. Add or change a Verifier test that would fail without the change. Name it `TEST_…`,
   declare it in the Verifier's `MAIN`, and update the test count in `MAIN`'s header
   and in the README.
3. Build both projects with no warnings beyond those disabled in the project (410, 5410).
4. Activate the Verifier and run it from the TcTestClient: every test passes.
5. Break the change on purpose and confirm a Verifier test goes red.

## 4. Releasing

1. Set `ProjectVersion` in `TestHarnessCore.plcproj`; build, so `Global_Version` and
   `F_GetVersion` follow.
2. Add the changelog entry, starting with results that can change on upgrade.
3. Save the library over `TestHarnessCore.library`.
4. Commit everything in one commit named `V<version>`, the repository's pattern.

## 5. Known gaps

- Struct comparison includes padding bytes, and assignment copies padding, so a struct
  from a function return value can differ from an equal one in its padding.
- `TestTypeName` names only the elementary types; others appear by type-class number.
- `TestValueString` renders REAL and LREAL with six decimals; two floats that differ
  further out are told apart only by their bytes.
