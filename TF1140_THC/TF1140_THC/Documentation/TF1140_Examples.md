# TF1140 Examples

A small library (ExampleLib) and a test project (ExampleLibTests) with 24 TF1140 test
cases and 3 failing tests. Together they use every assertion in the TF1140 API, the step
methods, preparations, CleanUp, and dynamic memory.

Verified on TF1140 2.0.6 (Tc3_PlcTestFramework 2.0.6, TcTestClientCli 2.0.6) with
TwinCAT 3.1.4026.28 on 2 December 2026: all 24 tests pass (exit code 0); with
INCLUDE_FAILING_TESTS, two of the failing tests fail as intended and
the leak test passes (see below).

The beginner guide, TF1140 for First-Time Unit Testers, explains all of this step by
step; this file is the map of the project.

## Contents

| Folder | What it holds |
|---|---|
| ExampleLib | The code under test. Marked as a library (VirtualLibrary) so the test project can reference it without installing it. |
| ExampleLibTests | MAIN, the PLC task, test doubles, a shared fixture, a preparation, and the test cases. |
| ci | A PowerShell runner for TcTestClientCli and pipeline sketches for Azure DevOps and GitHub Actions. |

## Opening it

The PLC projects are supplied without a .sln or .tsproj; let XAE create those.

1. In XAE, create a new TwinCAT XAE project (TwinCAT 3.1.4026 or later).
2. Right-click PLC, Add Existing Item, and choose ExampleLib/ExampleLib.plcproj.
3. Do the same for ExampleLibTests/ExampleLibTests.plcproj.
4. In ExampleLib's project properties, confirm "Allow the project to be referenced as a library" is set.
5. In ExampleLibTests' Library Manager, confirm ExampleLib, Tc3_PlcTestFramework, Tc2_Standard and Tc2_System resolve.
6. Build. Activate, with Autostart Boot Project on for ExampleLibTests.
7. Open the TF1140 test client, connect to the target, initialise, queue all. Or, from
   the ci folder: `.\Run-Tf1140Tests.ps1 -ClientPath <TcTestClientCli.exe> -Target 127.0.0.1.1.1 -ResultFile <path>\junit.xml -ExpectedTestCount 24`

If activation reports "The loaded symbol description does not match the plc application",
use Build > Rebuild Solution and activate again. With more than one PLC project in the
solution, tick Autostart Boot Project only on the one you are testing.

To see the failing tests, add INCLUDE_FAILING_TESTS to ExampleLibTests' compiler defines and rebuild. Leave it
out for CI.

## Libraries

| Library | Used for |
|---|---|
| Tc3_PlcTestFramework (TF1140) | FB_TestCaseBase, FB_TestCaseBasePrep, FB_TestPrepBase, F_CallTestController, all assertions. Licence TF1140: 7-day trial for local runs, full licence for pipelines. |
| ExampleLib (this repo) | The code under test, referenced as a project. |
| TestHarnessCore 0.1.0 | TestWait and TestBufferCompare in the two TEST_ tests. Install the library (or add its project to the solution) before building. |
| Tc2_Standard | TON in TonDebouncer and TEST_TonDebouncer_RealTime. |
| Tc2_System | T_MaxString, MEMSET. |
| Tc3_Module | Added by default. |

## Test catalogue

Every test function block starts with `TEST_`, which marks it at a glance (the TestHarnessCore convention; the original package used `Test_`). Two of them use TestHarnessCore 0.1.0: TEST_TonDebouncer_RealTime and TEST_ByteBuffer_RoundTrip.

| Category | Test | Shows |
|---|---|---|
| 01 Basics | TEST_MovingAverage_CountsSamples | Arrange, act, assert. AssertEqual through typed variables. Succeed. |
| 02 Floating point | TEST_ScaleRaw_EndPoints | AssertAbsEqual and choosing a tolerance. |
| 02 Floating point | TEST_ScaleRaw_LargeRange | AssertRelEqual for large magnitudes. |
| 02 Floating point | TEST_ScaleRaw_ClampsOutOfRange | Boundary values. AssertIsInRange. A padded struct compared field by field, because whole-struct comparison includes padding bytes. |
| 02 Floating point | TEST_ScaleRaw_RejectsZeroSpan | An error path. AssertFalse. |
| 02 Floating point | TEST_ScaleRaw_TableDriven | Many cases in one test, row number in the message. |
| 03 Comparisons | TEST_MovingAverage_Statistics | AssertIsGreaterThan, AssertIsLessThan and the OrEqualTo forms. |
| 03 Comparisons | TEST_MovingAverage_DropsOldest | Ring-buffer wrap-around. |
| 04 Booleans and state | TEST_LevelSwitch_Hysteresis | A sequence of inputs. AssertTrue and AssertFalse. |
| 05 Strings | TEST_FormatAlarmText_Layout | String AssertEqual and AssertContains. |
| 06 Pointers | TEST_TagRegistry_FindsRegistered | AssertIsNotNull, guarding a dereference. |
| 06 Pointers | TEST_TagRegistry_UnknownIsNull | AssertIsNull. |
| 06 Pointers | TEST_TagRegistry_RejectsInvalid | Invalid input is refused and not stored. |
| 07 Time | TEST_TonDebouncer_RealTime | Multi-cycle test with GetCurrentStep, IncStep, IncStepIf, GoToStep (test cases have all four). A wait bounded in scans with TestHarnessCore's TestWait, whose message names the step. |
| 07 Time | TEST_Debouncer_FakeClock | The same behaviour, exact and instant, with an injected fake clock. |
| 07 Time | TEST_Debouncer_IgnoresChatter | A negative test, with a check that it could fail. |
| 08 Test doubles | TEST_Valve_OpensOnFeedback | Fakes for I/O and time. Enum AssertEqual. |
| 08 Test doubles | TEST_Valve_WritesCommandOnce | A spy and an interaction test. |
| 08 Test doubles | TEST_Valve_FaultsOnTimeout | The failure path. AssertNotEqual, AssertContains. |
| 08 Test doubles | TEST_Valve_ResetClearsFault | Assert with a hand-built condition. |
| 08 Test doubles | TEST_Valve_RefusesOpenWhileFaulted | A refused command. |
| 08 Test doubles | TEST_Valve_NotConfiguredFaults | Configuration validation. |
| 09 Preparation | Prep_ValveOpened and TEST_Valve_ClosesFromOpen | FB_TestPrepBase, SucceedPreparation, FB_TestCaseBasePrep, a shared fixture. The preparation keeps its own step variable: in 2.0.6 FB_TestPrepBase has IncStep but not GetCurrentStep, GoToStep or CleanUp, and only five assertions (Assert, AssertTrue, AssertEqual, AssertAbsEqual, AssertRelEqual). |
| 10 Memory | TEST_ByteBuffer_RoundTrip | __NEW and __DELETE, release in CleanUp. A byte region compared with TestHarnessCore's TestBufferCompare. |
| 99 Failing tests | TEST_FAILING_WrongExpectation | What a failed assertion looks like (fails). |
| 99 Failing tests | TEST_FAILING_NeverFinishes | A missing Succeed, ended by the Timeout attribute (fails, TIMEOUTED_TEST). |
| 99 Failing tests | TEST_FAILING_ByteBuffer_Leak | A leak that passes every assertion and both memory modes of 2.0.6; only the TwinCAT log reports it when the runtime stops (passes). |

## Before you rely on it

- Built and run on TF1140 2.0.6 as stated at the top. On another version, build first and
  read the Error List: 2.0.6 renamed AssertIsNull/AssertIsNotNull's fValue to pValue and
  FB_TestPrepBase has no GetCurrentStep, GoToStep or CleanUp; both changes are already applied here.
- The ci script is written for the 2.0.6 client: kebab-case options, the suite
  initialization entry left out of the count, duplicate test names failing the build.
- TIME() in SystemClock and pointer indexing in ByteBuffer are standard TwinCAT 3 features. Confirm them in IntelliSense if the build complains.
- ExampleLib is teaching code. The valve's fault reaction assumes a spring-return valve. It is not for a real machine without review, and safety functions never belong in standard PLC code.
