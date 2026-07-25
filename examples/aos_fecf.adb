--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  Example: AOS Transfer Frame (CCSDS 732.0-B-4) with Frame Error Control
--  Field.
--
--  Builds a minimal frame body (primary header + 10-byte fill data field),
--  appends the big-endian two-byte FECF computed with CRC-16-CCITT-FALSE,
--  then verifies it. Also demonstrates that a flipped bit is detected.

with Ada.Text_IO;
with CCSDS;
with CCSDS.AOS_Frames;
with CCSDS.CRC16;

procedure AOS_FECF is
   package TIO renames Ada.Text_IO;
   package AOS renames CCSDS.AOS_Frames;
   package CRC renames CCSDS.CRC16;

   use type CCSDS.Byte;
   use type CCSDS.SE_Offset;

   Header : constant AOS.AOS_Frame_Header :=
     (Version     => AOS.AOS_Version,
      SCID        => 16#2A#,
      VCID        => 3,
      Frame_Count => 16#DEAD#,
      Signaling   => (Replay      => AOS.Not_Replay,
                      Count_Usage => AOS.Nominal,
                      Count_Cycle => 5));

   Hdr_Bytes : constant AOS.AOS_Header_Bytes := AOS.Encode_Header (Header);

   --  10-byte data field (mission-defined contents).
   Data : constant CCSDS.Byte_Array (0 .. 9) :=
     [16#A5#, 16#5A#, 16#01#, 16#02#, 16#03#,
      16#04#, 16#05#, 16#06#, 16#07#, 16#08#];

   --  Assemble frame body (header + data) in an all-zero buffer first,
   --  then append the FECF trailer.
   Frame : CCSDS.Byte_Array (0 .. AOS.AOS_Header_Size + Data'Length + 1)
     := [others => 0];
begin
   Frame (0 .. 5) := Hdr_Bytes;
   Frame (6 .. AOS.AOS_Header_Size + Data'Length - 1) := Data;

   declare
      Body_Part : constant CCSDS.Byte_Array :=
        Frame (0 .. AOS.AOS_Header_Size + Data'Length - 1);
      FECF : constant CRC.CRC16_Type := AOS.Compute_FECF (Body_Part);
   begin
      CRC.Write_BE
        (FECF,
         Frame (AOS.AOS_Header_Size + Data'Length),
         Frame (AOS.AOS_Header_Size + Data'Length + 1));
      TIO.Put_Line ("Computed FECF: 0x"
                    & Natural'Image (Natural (FECF)));
   end;

   if AOS.Verify_FECF (Frame) then
      TIO.Put_Line ("Verify_FECF on pristine frame: OK");
   else
      TIO.Put_Line ("Verify_FECF on pristine frame: UNEXPECTED FAIL");
      return;
   end if;

   --  Flip a bit in the data field.
   Frame (6) := Frame (6) xor 16#01#;
   if AOS.Verify_FECF (Frame) then
      TIO.Put_Line ("Verify_FECF after bit flip: UNEXPECTED PASS");
   else
      TIO.Put_Line ("Verify_FECF after bit flip: correctly rejected");
   end if;
end AOS_FECF;
