# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.1] - 2026-12-07

- Declare the GNAT 12 minimum for consumers.
- Clarify the unsupported CDS picosecond field and exercise its full encoding.
- Update the CI toolchain so the macOS tests run with the native compiler.

## [0.1.0] - 2026-04-17

Initial public release.

### Added
- `CCSDS` root package: shared types (`Byte`, `Byte_Array`, `SE_Offset`),
  `Space_Packet_Header`, `APID_Type`, `Sequence_Flag`, `Data_Length_Type`,
  decode status enums, and bit-packing helpers. Built on
  `System.Storage_Elements` (no `Ada.Streams` dependency — usable on
  Light and ZFP runtimes).
- `CCSDS.Space_Packets` (CCSDS 133.0-B-1): primary header encode /
  decode, full packet encode / decode, field extractors
  (`Extract_Version`, `Extract_Type`, `Extract_Sec_Header_Flag`,
  `Extract_APID`, `Extract_Seq_Flags`, `Extract_Seq_Count`,
  `Extract_Data_Length`). `Data_Length` field carries N−1 encoding
  per spec and is enforced at the `Encode_Packet` precondition.
- `CCSDS.Time_Codes` (CCSDS 301.0-B-4): CUC (unsegmented) and CDS
  (day-segmented) time codes with P-field parse / emit, explicit
  boundary checks on day / millisecond ranges.
- `CCSDS.AOS_Frames` (CCSDS 732.0-B-4): AOS Transfer Frame primary
  header, `Extract_SCID` / `Extract_VCID`, and Frame Error Control
  Field (`Compute_FECF` / `Verify_FECF`).
- `CCSDS.Encap_Packets` (CCSDS 133.1-B-3): Encapsulation Packet
  header with `Is_Encap_Packet` quick-check.
- `CCSDS.CFDP` (CCSDS 727.0-B-5): PDU header with variable-length
  entity IDs and transaction sequence numbers (1..8 bytes), plus the
  optional two-byte CRC trailer (`Compute_PDU_CRC` / `Verify_PDU_CRC`).
- `CCSDS.SLE` (CCSDS 132.0-B-3): service-type and delivery-mode
  enumerations, bind-state, diagnostics (types only — no wire
  protocol).
- `CCSDS.CRC16`: CRC-16-CCITT-FALSE (polynomial 0x1021, seed 0xFFFF,
  no reflection, no final XOR) used by AOS FECF and CFDP PDU CRC, and
  available as a standalone primitive. Canonical check value
  `0x29B1` for ASCII `"123456789"` is asserted in the test suite.
- Unit-test suites across 4 binaries (`test_space_packets`,
  `test_time_codes`, `test_stretch`, `test_crc16`) covering header
  round-trips, field extraction, reserved-field rejection, APID and
  sequence-count boundaries, CUC / CDS preamble decoding, AOS /
  Encap / CFDP / SLE functionality, and CRC-16 vectors (IETF / BBC /
  Rocksoft references).
- Runnable examples under `examples/` (space-packet round-trip, CUC
  time-code walk-through, AOS-with-FECF flow, CFDP with CRC trailer).
- GitHub Actions CI on Ubuntu and macOS running build, the full test
  suite, and `gnatprove --level=2`.

### Security
- SPARK Level 2 proof: 440 verification conditions discharged
  cleanly (0 unproved, 0 justified, 0 `pragma Assume`). Provers:
  CVC5, Z3, Trivial. Runtime-safety follows from the proofs (no
  buffer overflow, no array-index violation, no integer overflow on
  length / sequence fields, no uninitialised reads).
- No heap allocation anywhere; all packages are `pragma Pure`.
- No `Unchecked_Conversion`, `pragma Suppress`, or `System.Address`
  tricks in the core.

[Unreleased]: https://github.com/b-erdem/ccsds_ada/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/b-erdem/ccsds_ada/releases/tag/v0.1.0
