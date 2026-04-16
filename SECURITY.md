# Security Policy

## Supported Versions

Only the latest released minor version receives security fixes.

| Version | Supported |
| ------- | --------- |
| 0.2.x   | yes       |
| < 0.2   | no        |

## Reporting a Vulnerability

Please report suspected security issues privately by emailing
**baris@erdem.dev** with `[ccsds_ada security]` in the subject line.

If possible, include:
- a clear description of the issue,
- a minimal reproduction (byte sequence for the affected packet type,
  decoder call, expected vs. actual behaviour),
- the commit / tag you tested against,
- your assessment of impact.

Please do not open a public GitHub issue for security reports.

### Response timeline

- Acknowledgement: within 7 days.
- Initial assessment: within 14 days.
- Fix + coordinated disclosure: target 90 days, sooner for high-severity
  issues.

## Security Properties and Scope

`ccsds_ada` implements CCSDS protocol framing (Space Packet,
Time Codes, AOS, Encapsulation, CFDP, SLE) in Ada 2022 with SPARK
proofs.

- **Functional correctness**: the crate is proved at SPARK Level 2
  (398 verification conditions, 0 unproved, 0 `pragma Assume`, 0
  justified checks). Runtime safety (no buffer overflow, array-index
  violation, integer overflow on length / sequence fields, or
  uninitialised reads) follows from the proofs.
- **Strict bounds on every decoder**: each `Decode_*` procedure
  requires a minimum buffer length at the precondition level and
  returns structured errors via `Status` rather than raising.
- **N−1 encoding of `Data_Length`** (Space Packets): the field value
  is payload length minus one; `Encode_Packet` enforces this at the
  precondition and `Expected_Packet_Length` computes the
  correspondingly adjusted total.
- **No heap allocation**; all packages are `pragma Pure`.
- **No `Unchecked_Conversion`, `pragma Suppress`, or
  `System.Address`** in the core.

### Scope / limitations

- **CRC computation is not yet implemented.** AOS Transfer Frame and
  CFDP PDU headers carry a CRC presence flag but the crate does not
  currently compute or verify CRC-16-CCITT. If your application relies
  on CRC for frame integrity, validate CRCs at the application layer
  or with a separate crate until this lands.
- **Idle packets** (APID 0x7FF for Space Packets) are recognised at
  the type level but no special decode / validation logic is applied;
  the application layer is responsible for filtering idle packets if
  required.
- **Fill data** handling for AOS and Encapsulation is delegated to the
  application layer.
- **No side-channel claims**: these parsers are not intended to run in
  a timing-attack-sensitive context.

## Hardening Recommendations

- Build with `-gnata` (or `pragma Assertion_Policy (Check)`) if you are
  not using SPARK to verify preconditions statically.
- Reject packets with `Version /= 0` (already the default behaviour of
  `Decode_Header`).
- Validate CRC at the application layer where required by the mission.
