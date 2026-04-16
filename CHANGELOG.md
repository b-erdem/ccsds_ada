# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-04-15

Switched the byte-sequence representation to
`System.Storage_Elements.Storage_Array` so the crate can be used on
Light and ZFP runtimes without pulling in `Ada.Streams`. Breaking
change for callers of any `*_To_Bytes` / `*_From_Bytes` routine.

## [0.1.0] - 2026-04-10

Initial public release. Implements the Space Packet Protocol
(CCSDS 133.0-B-1), Time Code Formats (301.0-B-4 CUC and CDS), AOS
Transfer Frame primary header (732.0-B-4), Encapsulation Packet
(133.1-B-3), CFDP PDU (727.0-B-5), and SLE identifier helpers.

### Added
- `CCSDS.Space_Packets`: primary header encode / decode (6 bytes),
  `Encode_Packet` / `Decode_Packet` with payload, field extractors
  (`Extract_Version`, `Extract_Type`, `Extract_Sec_Header_Flag`,
  `Extract_APID`, `Extract_Seq_Flags`, `Extract_Seq_Count`,
  `Extract_Data_Length`). Data_Length field carries N−1 encoding per
  spec and is enforced at the Encode precondition.
- `CCSDS.Time_Codes`: CUC (unsegmented) and CDS (day-segmented) with
  P-field parsing.
- `CCSDS.AOS_Frames`: AOS Transfer Frame primary header,
  `Extract_SCID` / `Extract_VCID`.
- `CCSDS.Encap_Packets`: Encapsulation Packet header.
- `CCSDS.CFDP`: PDU header with variable-length entity IDs and
  transaction sequence numbers (1..8 bytes).
- `CCSDS.SLE`: SLE identifier helpers.
- 241 unit tests across `test_space_packets`, `test_time_codes`, and
  `test_stretch` (AOS / Encap / CFDP / SLE).
- GitHub Actions CI on Ubuntu and macOS running build, tests, and
  gnatprove Level 2.

### Security
- 398 SPARK Level 2 proof obligations discharged cleanly (0 unproved,
  0 `pragma Assume`, 0 justified checks). Provers: CVC5, Z3, Trivial.
- No heap allocation; `pragma Pure` on all packages.
- No `Unchecked_Conversion`, `pragma Suppress`, or `System.Address`
  tricks.

[Unreleased]: https://github.com/b-erdem/ccsds_ada/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/b-erdem/ccsds_ada/releases/tag/v0.2.0
[0.1.0]: https://github.com/b-erdem/ccsds_ada/releases/tag/v0.1.0
