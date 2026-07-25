--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CRC-16-CCITT-FALSE used across the CCSDS protocol suite.
--
--  Referenced by:
--    - CCSDS 133.0-B-2 Section 4.1.3.2     (Space Packet optional CRC)
--    - CCSDS 732.0-B-4 Section 4.1.4.4     (AOS Frame Error Control Field)
--    - CCSDS 727.0-B-5 Section 5.2.2       (CFDP PDU CRC)
--    - CCSDS 231.0-B-4 Section 3.1.4       (TC Frame CRC)
--
--  Parameters (CCSDS / CRC-16-CCITT-FALSE):
--    - Polynomial   : 0x1021 (x^16 + x^12 + x^5 + 1)
--    - Initial      : 0xFFFF
--    - Input  refl. : no
--    - Output refl. : no
--    - Final XOR    : 0x0000
--    - Check value  : 0x29B1 for ASCII "123456789"
--
--  This is the "CRC-16/XMODEM" polynomial with a 0xFFFF seed, also
--  known as CRC-16-CCITT-FALSE in common CRC catalogues. Do NOT confuse
--  with CRC-16/KERMIT (same polynomial, reflected, seed 0x0000, which
--  the Williams catalogue once mis-labelled as "CRC-CCITT").

package CCSDS.CRC16 is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;
   use type Interfaces.Unsigned_16;

   --  CRC-16 register value.
   subtype CRC16_Type is Interfaces.Unsigned_16;

   --  Canonical CRC-16-CCITT-FALSE parameters.
   Initial_Value : constant CRC16_Type := 16#FFFF#;
   Check_Value   : constant CRC16_Type := 16#29B1#;  --  over "123456789"

   --  Compute the CRC-16-CCITT-FALSE over Data in a single call.
   --
   --  Iterates bit-by-bit; straightforward to prove. At 400k+ cps even on
   --  a modest CPU this is fast enough for the buffer sizes CCSDS frames
   --  carry (typically &lt;= 64 KiB per AOS frame).
   function Compute (Data : Byte_Array) return CRC16_Type
     with Pre  => Data'First >= 0
                  and then Data'Last < SE_Offset'Last,
          Post => Compute'Result in CRC16_Type'Range;

   --  Streaming variant: fold Byte into a running CRC register.
   --  Use for incremental computation across multiple buffers or
   --  across a frame with trailer separation.
   function Update (CRC : CRC16_Type; B : Byte) return CRC16_Type
     with Inline,
          Post => Update'Result in CRC16_Type'Range;

   --  Serialise a CRC-16 value into two big-endian bytes (the wire order
   --  CCSDS uses for every CRC trailer in the suite).
   procedure Write_BE
     (CRC      : CRC16_Type;
      Out_High : out Byte;
      Out_Low  : out Byte)
     with Inline,
          Global => null,
          Depends => ((Out_High, Out_Low) => CRC);

   --  Parse a big-endian 2-byte CRC trailer into a CRC16_Type.
   function Read_BE (High, Low : Byte) return CRC16_Type
     with Inline,
          Post => Read_BE'Result in CRC16_Type'Range;

   --  Verify Data against an appended 2-byte big-endian CRC trailer.
   --
   --  `Full` must be the payload plus the trailer (last two bytes are
   --  the CRC). The function re-computes the CRC over the payload
   --  portion and returns True iff it matches the trailer.
   function Verify_Trailer (Full : Byte_Array) return Boolean
     with Pre => Full'First >= 0
                 and then Full'Last < SE_Offset'Last
                 and then Full'Length >= 2;

end CCSDS.CRC16;
