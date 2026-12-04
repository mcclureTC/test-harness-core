# TestHarnessCore

A small library that adds to Beckhoff's TwinCAT 3 Test Framework (TF1140) what
TF1140 does not do: comparisons whose failure messages show both values, a wait
bounded in scans that names the step it was waiting in, and messages that mark a
test as errored or skipped.

Every test stays an ordinary TF1140 test: it `EXTENDS FB_TestCaseBase`, uses TF1140's
own assertions, steps and `Succeed()`, and is run by the TcTestClient or
`TcTestClientCli.exe`. TestHarnessCore returns values that the test passes to
TF1140's `Assert`. It holds no reference to the test and references no TF1140 type.

Version 0.1.1. Requires TwinCAT 3.1 build 4026 or later; tests also need TF1140
(tested against 2.0.6).

---

## What it adds

| Part | What it does | Why TF1140 needs it |
|---|---|---|
| `TestValueCompare(Expected, Actual) : ST_CompareResult` | Compares any two values under TF1140's rules and says why they differ, with both values rendered | TF1140 prints a struct as nothing and rounds an LREAL until two different values look the same |
| `TestBufferCompare(Expected, ExpectedLength, Actual, ActualLength) : ST_CompareResult` | Compares two byte regions: length first, then the offset of the first difference | TF1140 has no byte comparison |
| `TestValueString(Value) : T_MaxString` | Renders any value for a message; structs and arrays as bytes | For messages you build yourself |
| `TestWait` | Waits for a condition for at most N scans: `Poll(Condition, Cycles, StepLabel)`, `HasExpired`, `Message`, `Reset()` | TF1140's timeout is wall clock and names no step |
| `TestErroredMessage(Reason)`, `TestSkippedMessage(Reason)` | `ERRORED: …` and `SKIPPED: …` messages for `Assert` and `Succeed` | TF1140 has only pass and fail |

Helpers used by those parts are public too: `TestValueBrief`, `TestValueBytes`,
`TestValueAsLReal`, `TestValueIsFloat`, `TestValueIsText`, `TestTypeName`,
`TestTimeoutDiagnostic`, `ST_CompareResult`, `ST_NumericValue`, `E_FailureKind`.

---

## What a test looks like

```iecst
{ attribute 'Name'     := 'the axis homes to the reference position' }
{ attribute 'Category' := 'Gantry/Integration/Axes' }
{ attribute 'Timeout'  := 't#10s' }        // backstop; TestWait fires first
FUNCTION_BLOCK TEST_AxisHomesToReference EXTENDS FB_TestCaseBase
VAR
    _Axis           : I_Axis;
    _HomingWait     : TestWait;
    _ActualPosition : LREAL;           // mm
    _FailureMessage : T_MaxString;     // held until the axis is released
END_VAR
VAR CONSTANT
    PhaseStart := 0;  PhaseHoming := 1;  PhaseRelease := 2;  PhaseJudge := 3;
END_VAR

CASE GetCurrentStep() OF
    PhaseStart:
        _FailureMessage := '';
        _HomingWait.Reset();
        _Axis.Home();
        IncStep();

    PhaseHoming:
        IF _HomingWait.Poll(Condition := _Axis.IsHomed, Cycles := 500, StepLabel := 'Homing') THEN
            _ActualPosition := _Axis.Position;              // observe while holding
            IncStep();
        ELSIF _HomingWait.HasExpired THEN
            _FailureMessage := _HomingWait.Message;         // fail after the release
            IncStep();
        END_IF

    PhaseRelease:
        _Axis.Disable();
        IF NOT _Axis.IsEnabled THEN IncStep(); END_IF

    PhaseJudge:                                             // judge what was observed
        IF _FailureMessage <> '' THEN
            Assert(bCondition := FALSE, sMessage := _FailureMessage);
        ELSE
            AssertAbsEqual(fActual := _ActualPosition, fExpected := 0.0, fTolerance := 0.01,
                           sMessage := 'home position, mm');
            Succeed();
        END_IF
END_CASE
```

Two conventions run through the library and its examples:

- **Test function blocks start with `TEST_`**, so they are easy to pick out.
- **Every argument is named** (`sMessage := …`), never positional, so a parameter
  that is renamed or reordered becomes a compile error, not a swapped value.

The [Implementation Guide](Implementation_Guide.md) covers each part and the
patterns: observe, release, then assert; setup as steps; errored versus failed.

---

## The Verifier

`TestHarnessCoreVerifier` is the library's own test project: 12 TF1140 tests of the
comparison rules, rendering, `TestWait` and the message prefixes. Build it, activate
it, and run it from the TcTestClient; all 12 should pass.

---

## Coming from 0.0.x

0.1.0 was a breaking release. TF1140 now does what THC's runner did, so the runner,
suites, registry, run, reporters and their interfaces are gone. What is left is
listed above. See the [changelog](CHANGELOG.md) for everything removed and for the
one rule that changed: `TestValueCompare` now treats different types as a mismatch,
as TF1140 does.

## License

See [License.md](License.md).
