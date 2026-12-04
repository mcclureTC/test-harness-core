# TestHarnessCore 0.1.0: applying this update

These files were written without TwinCAT, so nothing here has been compiled. The
first build is the first check.

## 1. Apply

Copy the contents of this package over a working copy of the `V0.1.0` branch, made
from `main` at `90559bf` (V 0.0.11). Then delete the files listed in
`DELETED_FILES.txt`; copying cannot remove them. With git:

```
git rm --pathspec-from-file=DELETED_FILES.txt
```

## 2. Build and check

1. Open `TestHarnessCore/TestHarnessCore.sln` in XAE (3.1.4026 or later).
2. Build the library project. Expect no errors. The parts most likely to need a
   touch, because their exact form could not be checked without a compiler:
   - `TestTypeName`: the `ELSE` branch converts the type-class enum with
     `TO_DINT(TypeClass)`;
   - `BYTE_TO_HEXSTR(in :=, iPrecision :=, bLoCase :=)` and
     `WSTRING_TO_STRING2(pDstString :=, pSrcWString :=, nDstSize :=)`, written with
     parameter names from Beckhoff's documentation.
3. Install the library (or keep the project reference), then build the Verifier. It now
   references `Tc3_PlcTestFramework`.
4. Activate the Verifier with Autostart Boot Project on, connect the TcTestClient,
   initialise and queue all. **Expect 12 tests, all passing** (11 when 0.1.0 was first delivered; the twelfth, `TEST_CompareFloatsBitForBit`, came from comparing floats with TF1140's `AssertEqual`).
5. Save the library over `TestHarnessCore.library`, so the committed file is 0.1.0.

## 3. Commit

One commit, named `V0.1.0` like the earlier releases. Before committing, check that
`git status` shows:

- `ProjectVersion` 0.1.0 in `TestHarnessCore.plcproj`, and `Global_Version` and
  `F_GetVersion` at 0.1.0 after the build;
- `TestHarnessCore.library` modified;
- every file in `DELETED_FILES.txt` deleted, including `ExternalTypes.tmc`;
- no generated `TestHarnessCore.tmc` or `TestHarnessCoreVerifier.tmc`.

`.gitignore` still exempts `ExternalTypes.tmc`; the line is now unused and harmless.

## 4. The examples

`TF1140_Examples_2.0.6_THC.zip` is the 2.0.6 examples package with two tests
rewritten to use TestHarnessCore 0.1.0 and renamed `TEST_…`:
`TEST_TonDebouncer_RealTime` (`TestWait`) and `TEST_ByteBuffer_RoundTrip`
(`TestBufferCompare`). `Test_ScaleRaw_ClampsOutOfRange` keeps its original name and
compares its struct field by field, because the struct has padding.
ExampleLibTests now references TestHarnessCore, so install 0.1.0 first. The expected count stays at 24.
