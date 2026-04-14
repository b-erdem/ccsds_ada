# ccsds_ada

[![CI](https://github.com/b-erdem/ccsds_ada/actions/workflows/ci.yml/badge.svg)](https://github.com/b-erdem/ccsds_ada/actions/workflows/ci.yml)

A [CCSDS](https://public.ccsds.org/default.aspx) protocol suite for Ada 2022, built with [SPARK](https://www.adacore.com/about-spark) formal verification.

All protocol encoders and decoders are **100% SPARK-proved** at Level 2 -- mathematically guaranteed free of runtime errors (no buffer overflows, no range violations, no integer overflows, no uninitialized reads).

## Standards implemented

| Standard | Package | Scope |
|----------|---------|-------|
| [CCSDS 133.0-B-1](https://public.ccsds.org/Pubs/133x0b2e1.pdf) | `CCSDS.Space_Packets` | Full primary header encode/decode/validate, full packet encode/decode |
| [CCSDS 301.0-B-4](https://public.ccsds.org/Pubs/301x0b4e1.pdf) | `CCSDS.Time_Codes` | CUC (unsegmented) and CDS (day segmented) encode/decode with P-field |
| [CCSDS 732.0-B-4](https://public.ccsds.org/Pubs/732x0b4.pdf) | `CCSDS.AOS_Frames` | AOS Transfer Frame primary header encode/decode/extract |
| [CCSDS 133.1-B-3](https://public.ccsds.org/Pubs/133x1b3e1.pdf) | `CCSDS.Encap_Packets` | Encapsulation Packet header encode/decode |
| [CCSDS 727.0-B-5](https://public.ccsds.org/Pubs/727x0b5.pdf) | `CCSDS.CFDP` | CFDP PDU header with variable-length entity IDs and transaction seq nums |
| [CCSDS 132.0-B-3](https://public.ccsds.org/Pubs/132x0b3.pdf) | `CCSDS.SLE` | Service types, delivery modes, bind states, diagnostics (types only) |

## Key properties

- **Formally verified** -- 381 proof obligations, 0 unproved (CVC5/Z3)
- **Standards compliant** -- reserved field values rejected, field-width overflow prevented by contract
- **No heap allocation** -- stack-only, suitable for embedded and safety-critical systems
- **Stateless** -- `pragma Pure`, no global state, no side effects
- **No exceptions** -- all errors reported via status enums in result records
- **Zero dependencies** -- only the Ada standard library

## Installation

```bash
alr with ccsds_ada
```

Or add to your `alire.toml`:

```toml
[[depends-on]]
ccsds_ada = "~0.1.0"
```

## Quick start

### Encoding a Space Packet

```ada
with Ada.Streams; use Ada.Streams;
with CCSDS;
with CCSDS.Space_Packets;

procedure Example is
   package SP renames CCSDS.Space_Packets;

   Header : constant CCSDS.Space_Packet_Header :=
     (Version     => CCSDS.Current_Version,
      Packet_Type => CCSDS.Telemetry,
      Sec_Header  => CCSDS.Absent,
      App_Id      => 42,
      Seq_Flags   => CCSDS.Standalone,
      Seq_Count   => 1,
      Data_Length  => 3);  --  N-1 encoding: 4 bytes of payload

   Payload : constant Stream_Element_Array (0 .. 3) :=
     [16#DE#, 16#AD#, 16#BE#, 16#EF#];

   Packet : constant Stream_Element_Array :=
     SP.Encode_Packet (Header, Payload);
begin
   --  Packet is now a 10-byte CCSDS Space Packet
   null;
end Example;
```

### Decoding a Space Packet

```ada
with Ada.Streams; use Ada.Streams;
with CCSDS;
with CCSDS.Space_Packets;

procedure Example is
   package SP renames CCSDS.Space_Packets;

   Data : constant Stream_Element_Array := ...;  --  raw bytes
   R    : constant CCSDS.Packet_Decode_Result := SP.Decode_Packet (Data);
begin
   if R.Status = CCSDS.OK then
      --  R.Header contains the decoded primary header
      --  R.Data_First .. R.Data_Last bounds the data field in Data
      null;
   end if;
end Example;
```

### Time codes (CUC/CDS)

```ada
with CCSDS.Time_Codes;

procedure Example is
   package TC renames CCSDS.Time_Codes;

   --  Encode a CUC timestamp (4-byte coarse, 2-byte fine)
   T : constant TC.CUC_Time :=
     (Preamble => (Coarse_Len => 4, Fine_Len => 2),
      Coarse   => 1_000_000,
      Fine     => 32768);

   Encoded : constant CCSDS.Byte_Array := TC.Encode_CUC (T);
   R       : constant TC.CUC_Decode_Result := TC.Decode_CUC (Encoded);
begin
   pragma Assert (R.Status = TC.OK);
   pragma Assert (R.Time.Coarse = 1_000_000);
end Example;
```

## Error handling

Each package has its own decode status enum and result record. No exceptions are raised -- callers check the `.Status` field:

```ada
type Decode_Status is (OK, Err_Truncated, Err_Invalid_Version, ...);

type Header_Decode_Result is record
   Status : Decode_Status;
   Header : Space_Packet_Header;
end record;
```

## SPARK proof status

```
SPARK Analysis results   Total   Flow   Provers   Unproved
Run-time Checks            294      .       294          .
Assertions                  14      .        14          .
Functional Contracts        27      .        27          .
Termination                 44     44         .          .
Initialization               2      2         .          .
Total                      381     46       335          .
```

All 381 checks proved. No `pragma Assume` or `Justified` annotations.

### Running proofs locally

```bash
# Requires gnatprove >= 15.1
gnatprove -P ccsds_ada.gpr -j0 --level=2 --timeout=30 \
  -u ccsds-space_packets.adb \
  -u ccsds-time_codes.adb \
  -u ccsds-aos_frames.adb \
  -u ccsds-encap_packets.adb \
  -u ccsds-cfdp.adb
```

## Building and testing

```bash
alr build                                        # build the library
alr exec -- gprbuild -P test_ccsds.gpr -p        # build tests
bin/test_space_packets                            # 76 tests
bin/test_time_codes                               # 74 tests
bin/test_stretch                                  # 91 tests (AOS, Encap, CFDP, SLE)
```

## Requirements

- **GNAT** >= 15.1 with Ada 2022 support
- **gnatprove** >= 15.1 (for running SPARK proofs only -- not a library dependency)
- **Alire** >= 2.0 (package manager)

## License

Apache-2.0 -- see [LICENSE](LICENSE).
