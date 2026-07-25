--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  Tests for CCSDS.CRC16 (CRC-16-CCITT-FALSE).
--
--  Vectors come from the Rocksoft / Reveng CRC catalogue entry
--  "CRC-16/IBM-3740" (a.k.a. CRC-16/CCITT-FALSE, CRC-16/AUTOSAR):
--    width=16 poly=0x1021 init=0xFFFF refin=false refout=false
--    xorout=0x0000 check=0x29B1 residue=0x0000
--
--  AOS FECF and CFDP PDU CRC both use this parameter set; this
--  suite also exercises the Write_BE / Read_BE / Verify_Trailer
--  helpers and the AOS_Frames / CFDP convenience wrappers.

with Ada.Command_Line;
with Ada.Text_IO;
with Interfaces;
with CCSDS;
with CCSDS.CRC16;
with CCSDS.AOS_Frames;
with CCSDS.CFDP;

procedure Test_CRC16 is

   package TIO renames Ada.Text_IO;
   package CRC renames CCSDS.CRC16;
   package AOS renames CCSDS.AOS_Frames;
   package CF  renames CCSDS.CFDP;

   use type Interfaces.Unsigned_16;
   use type CCSDS.Byte;
   use type CCSDS.SE_Offset;

   Passes : Natural := 0;
   Fails  : Natural := 0;

   procedure Check_U16 (Name : String; Expected, Actual : CRC.CRC16_Type) is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=0x" & Expected'Image
            & " actual=0x" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_U16;

   procedure Check_Bool (Name : String; Expected, Actual : Boolean) is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Bool;

   procedure Note (S : String) is
   begin
      TIO.Put_Line ("  " & S);
   end Note;

   --  Helper: ASCII Byte_Array for a string literal.
   function To_Bytes (S : String) return CCSDS.Byte_Array is
      Result : CCSDS.Byte_Array (0 .. CCSDS.SE_Offset (S'Length) - 1)
        := [others => 0];
      J : CCSDS.SE_Offset := 0;
   begin
      for I in S'Range loop
         Result (J) := CCSDS.Byte (Character'Pos (S (I)));
         J := J + 1;
      end loop;
      return Result;
   end To_Bytes;

begin
   TIO.Put_Line ("===========================");
   TIO.Put_Line ("CCSDS.CRC16 test suite");
   TIO.Put_Line ("===========================");

   --  Vector 1: empty input yields the seed 0xFFFF.
   Note ("Empty input -> initial value 0xFFFF:");
   Check_U16 ("empty-input CRC", CRC.Initial_Value,
              CRC.Compute (CCSDS.Byte_Array'(1 .. 0 => 0)));

   --  Vector 2: canonical check value 0x29B1 for ASCII "123456789".
   Note ("Canonical ""123456789"" -> 0x29B1:");
   Check_U16 ("check-value", 16#29B1#, CRC.Compute (To_Bytes ("123456789")));
   Check_U16 ("exposed Check_Value constant", 16#29B1#, CRC.Check_Value);

   --  Vector 3: single byte 0x00 (Reveng table entry for CCITT-FALSE).
   Note ("Single byte 0x00 -> 0xE1F0:");
   Check_U16 ("single-0x00", 16#E1F0#,
              CRC.Compute (CCSDS.Byte_Array'(0 => 16#00#)));

   --  Vector 4: single byte 0xA5.
   Note ("Single byte 0xA5 -> 0x04BF:");
   Check_U16 ("single-0xA5", 16#04BF#,
              CRC.Compute (CCSDS.Byte_Array'(0 => 16#A5#)));

   --  Vector 5: the "cat" text.
   Note ("ASCII ""cat"" -> 0x08AF:");
   Check_U16 ("cat", 16#08AF#, CRC.Compute (To_Bytes ("cat")));

   --  Vector 6: streaming Update should match the single-shot Compute.
   declare
      Data : constant CCSDS.Byte_Array := To_Bytes ("CCSDS");
      One_Shot : constant CRC.CRC16_Type := CRC.Compute (Data);
      Streamed : CRC.CRC16_Type := CRC.Initial_Value;
   begin
      for I in Data'Range loop
         Streamed := CRC.Update (Streamed, Data (I));
      end loop;
      Note ("Streaming Update vs one-shot Compute:");
      Check_U16 ("streaming-equals-one-shot", One_Shot, Streamed);
   end;

   --  Vector 7: Write_BE / Read_BE round trip.
   declare
      H, L : CCSDS.Byte;
   begin
      CRC.Write_BE (16#29B1#, H, L);
      Note ("Write_BE (0x29B1) -> [0x29, 0xB1]:");
      Check_Bool ("Write_BE high byte", True, H = 16#29#);
      Check_Bool ("Write_BE low byte", True, L = 16#B1#);
      Check_U16 ("Read_BE round trip", 16#29B1#, CRC.Read_BE (H, L));
   end;

   --  Vector 8: Verify_Trailer rejects mutation.
   declare
      Payload  : constant CCSDS.Byte_Array := To_Bytes ("123456789");
      CRC_Val  : constant CRC.CRC16_Type := CRC.Compute (Payload);
      Framed   : CCSDS.Byte_Array (0 .. Payload'Length + 1) := [others => 0];
   begin
      Framed (0 .. Payload'Length - 1) := Payload;
      CRC.Write_BE
        (CRC_Val,
         Framed (Payload'Length),
         Framed (Payload'Length + 1));
      Note ("Verify_Trailer on pristine frame:");
      Check_Bool ("pristine frame", True, CRC.Verify_Trailer (Framed));

      --  Flip one payload bit and confirm rejection.
      Framed (0) := Framed (0) xor 16#01#;
      Note ("Verify_Trailer on mutated frame:");
      Check_Bool ("mutated frame rejected", False, CRC.Verify_Trailer (Framed));

      --  Restore and mutate the trailer instead.
      Framed (0) := Framed (0) xor 16#01#;
      Framed (Payload'Length) :=
        Framed (Payload'Length) xor 16#80#;
      Note ("Verify_Trailer on mutated trailer:");
      Check_Bool ("mutated trailer rejected",
                  False,
                  CRC.Verify_Trailer (Framed));
   end;

   --  Vector 9: AOS FECF wrapper delegates correctly.
   declare
      Body_Bytes : constant CCSDS.Byte_Array := To_Bytes ("123456789");
      Expected   : constant CRC.CRC16_Type := 16#29B1#;
   begin
      Note ("AOS_Frames.Compute_FECF delegates to CRC16:");
      Check_U16 ("AOS FECF", Expected, AOS.Compute_FECF (Body_Bytes));
   end;

   declare
      Payload  : constant CCSDS.Byte_Array := To_Bytes ("AOS_BODY");
      Trailer  : CCSDS.Byte_Array (0 .. 1) := [others => 0];
      Framed   : CCSDS.Byte_Array (0 .. Payload'Length + 1) := [others => 0];
   begin
      Framed (0 .. Payload'Length - 1) := Payload;
      CRC.Write_BE
        (AOS.Compute_FECF (Payload),
         Trailer (0),
         Trailer (1));
      Framed (Payload'Length)     := Trailer (0);
      Framed (Payload'Length + 1) := Trailer (1);
      Note ("AOS_Frames.Verify_FECF accepts valid frame:");
      Check_Bool ("AOS Verify_FECF valid", True, AOS.Verify_FECF (Framed));
      Framed (Payload'Length + 1) := Framed (Payload'Length + 1) xor 16#01#;
      Note ("AOS_Frames.Verify_FECF rejects tampered trailer:");
      Check_Bool ("AOS Verify_FECF tampered",
                  False,
                  AOS.Verify_FECF (Framed));
   end;

   --  Vector 10: CFDP CRC wrapper delegates correctly.
   declare
      Body_Bytes : constant CCSDS.Byte_Array := To_Bytes ("123456789");
      Expected   : constant CRC.CRC16_Type := 16#29B1#;
   begin
      Note ("CFDP.Compute_PDU_CRC delegates to CRC16:");
      Check_U16 ("CFDP Compute_PDU_CRC", Expected,
                 CF.Compute_PDU_CRC (Body_Bytes));
   end;

   declare
      Payload  : constant CCSDS.Byte_Array := To_Bytes ("PDU-PAYLOAD");
      Framed   : CCSDS.Byte_Array (0 .. Payload'Length + 1) := [others => 0];
   begin
      Framed (0 .. Payload'Length - 1) := Payload;
      CRC.Write_BE
        (CF.Compute_PDU_CRC (Payload),
         Framed (Payload'Length),
         Framed (Payload'Length + 1));
      Note ("CFDP.Verify_PDU_CRC accepts valid frame:");
      Check_Bool ("CFDP Verify_PDU_CRC valid", True,
                  CF.Verify_PDU_CRC (Framed));
      Framed (0) := Framed (0) xor 16#FF#;
      Note ("CFDP.Verify_PDU_CRC rejects mutated payload:");
      Check_Bool ("CFDP Verify_PDU_CRC mutated",
                  False,
                  CF.Verify_PDU_CRC (Framed));
   end;

   TIO.Put_Line ("========================");
   TIO.Put_Line (Integer'Image (Passes) & " passed,"
                 & Integer'Image (Fails) & " failed");

   if Fails = 0 then
      TIO.Put_Line ("ALL TESTS PASSED");
      Ada.Command_Line.Set_Exit_Status (0);
   else
      TIO.Put_Line ("TESTS FAILED");
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
end Test_CRC16;
