--  Copyright (C) 2025 Baris Erdem <baris@erdem.dev>
--  SPDX-License-Identifier: Apache-2.0

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Streams;
with Interfaces;
with CCSDS;
with CCSDS.Time_Codes;

procedure Test_Time_Codes is

   package TIO renames Ada.Text_IO;
   package SE renames Ada.Streams;
   package TC renames CCSDS.Time_Codes;

   use type SE.Stream_Element_Offset;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   use type TC.CUC_Decode_Status;
   use type TC.CDS_Decode_Status;
   use type TC.CUC_Coarse_Octets;
   use type TC.CUC_Fine_Octets;
   use type TC.CDS_Epoch;
   use type TC.CDS_Day_Length;

   Passes : Natural := 0;
   Fails  : Natural := 0;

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

   ---------------------------------------------------------------
   --  CUC Tests
   ---------------------------------------------------------------
   procedure Test_CUC_Decode is
      --  P-field: 0_001_11_00 = 0x1C
      --  Time code ID = 001 (Level 1)
      --  Coarse octets = 11 + 1 = 4
      --  Fine octets = 00 = 0
      --  Coarse value = 0x01020304
      Data : constant CCSDS.Byte_Array (0 .. 4) :=
        [16#1C#, 16#01#, 16#02#, 16#03#, 16#04#];
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Data);
   begin
      TIO.Put_Line ("  CUC decode (4-byte coarse, no fine):");
      Check_Bool ("cuc_status", True, R.Status = TC.OK);
      Check_Bool ("cuc_coarse_len", True,
                  R.Time.Preamble.Coarse_Len = 4);
      Check_Bool ("cuc_fine_len", True,
                  R.Time.Preamble.Fine_Len = 0);
      Check_Bool ("cuc_coarse", True,
                  R.Time.Coarse = 16#01020304#);
      Check_Bool ("cuc_fine", True, R.Time.Fine = 0);
      Check_Bool ("cuc_length", True, R.Length = 5);
   end Test_CUC_Decode;

   procedure Test_CUC_With_Fine is
      --  P-field: 0_001_11_10 = 0x1E
      --  Coarse = 4, Fine = 2
      --  Coarse value = 0x00000001, Fine = 0x8000
      Data : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#1E#, 16#00#, 16#00#, 16#00#, 16#01#, 16#80#, 16#00#];
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Data);
   begin
      TIO.Put_Line ("  CUC decode (4-byte coarse, 2-byte fine):");
      Check_Bool ("cuc2_status", True, R.Status = TC.OK);
      Check_Bool ("cuc2_coarse_len", True,
                  R.Time.Preamble.Coarse_Len = 4);
      Check_Bool ("cuc2_fine_len", True,
                  R.Time.Preamble.Fine_Len = 2);
      Check_Bool ("cuc2_coarse", True, R.Time.Coarse = 1);
      Check_Bool ("cuc2_fine", True, R.Time.Fine = 16#8000#);
   end Test_CUC_With_Fine;

   procedure Test_CUC_Roundtrip is
      T : constant TC.CUC_Time :=
        (Preamble => (Coarse_Len => 4, Fine_Len => 2),
         Coarse   => 16#AABBCCDD#,
         Fine     => 16#1234#);
      Encoded : constant CCSDS.Byte_Array := TC.Encode_CUC (T);
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Encoded);
   begin
      TIO.Put_Line ("  CUC roundtrip:");
      Check_Bool ("cuc_rt_status", True, R.Status = TC.OK);
      Check_Bool ("cuc_rt_coarse", True, R.Time.Coarse = T.Coarse);
      Check_Bool ("cuc_rt_fine", True, R.Time.Fine = T.Fine);
      Check_Bool ("cuc_rt_coarse_len", True,
                  R.Time.Preamble.Coarse_Len = T.Preamble.Coarse_Len);
      Check_Bool ("cuc_rt_fine_len", True,
                  R.Time.Preamble.Fine_Len = T.Preamble.Fine_Len);
   end Test_CUC_Roundtrip;

   procedure Test_CUC_Invalid_Pfield is
      --  P-field: 0_000_00_00 = 0x00 (Time Code ID = 000, invalid for CUC)
      Data : constant CCSDS.Byte_Array (0 .. 4) :=
        [16#00#, 16#01#, 16#02#, 16#03#, 16#04#];
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Data);
   begin
      TIO.Put_Line ("  CUC invalid P-field:");
      Check_Bool ("cuc_bad_pf", True,
                  R.Status = TC.Err_Invalid_Pfield);
   end Test_CUC_Invalid_Pfield;

   procedure Test_CUC_Min_Coarse is
      --  P-field: 0_001_00_00 = 0x10
      --  Coarse = 1, Fine = 0
      Data : constant CCSDS.Byte_Array (0 .. 1) :=
        [16#10#, 16#FF#];
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Data);
   begin
      TIO.Put_Line ("  CUC minimum (1-byte coarse):");
      Check_Bool ("cuc_min_status", True, R.Status = TC.OK);
      Check_Bool ("cuc_min_coarse_len", True,
                  R.Time.Preamble.Coarse_Len = 1);
      Check_Bool ("cuc_min_coarse", True, R.Time.Coarse = 16#FF#);
   end Test_CUC_Min_Coarse;

   ---------------------------------------------------------------
   --  CDS Tests
   ---------------------------------------------------------------
   procedure Test_CDS_Decode is
      --  P-field: 0_100_0_0_00 = 0x40
      --  Time Code ID = 100 (CDS)
      --  Epoch = 0 (CCSDS 1958)
      --  Day Length = 0 (16-bit)
      --  Sub-ms = 00 (none)
      --  Day = 0x1234 = 4660
      --  MS  = 0x00015180 = 86400 (= 86.4 seconds)
      Data : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#40#,
         16#12#, 16#34#,
         16#00#, 16#01#, 16#51#, 16#80#];
      R : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data);
   begin
      TIO.Put_Line ("  CDS decode (16-bit day, no sub-ms):");
      Check_Bool ("cds_status", True, R.Status = TC.OK);
      Check_Bool ("cds_epoch", True,
                  R.Time.Epoch = TC.CCSDS_Epoch);
      Check_Bool ("cds_day_len", True,
                  R.Time.Day_Len = TC.Day_16_Bit);
      Check_Bool ("cds_day", True, R.Time.Day = 16#1234#);
      Check_Bool ("cds_ms", True, R.Time.Milliseconds = 16#00015180#);
      Check_Bool ("cds_no_sub", True, not R.Time.Has_Submilli);
      Check_Bool ("cds_length", True, R.Length = 7);
   end Test_CDS_Decode;

   procedure Test_CDS_With_Submilli is
      --  P-field: 0_100_0_0_01 = 0x41
      --  Sub-ms = 01 (microseconds present)
      --  Day = 1000, MS = 43200000 (12 hours), Sub = 500
      Data : constant CCSDS.Byte_Array (0 .. 8) :=
        [16#41#,
         16#03#, 16#E8#,
         16#02#, 16#93#, 16#2E#, 16#00#,
         16#01#, 16#F4#];
      R : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data);
   begin
      TIO.Put_Line ("  CDS decode (with sub-ms):");
      Check_Bool ("cds_sub_status", True, R.Status = TC.OK);
      Check_Bool ("cds_sub_day", True, R.Time.Day = 1000);
      Check_Bool ("cds_sub_ms", True,
                  R.Time.Milliseconds = 43200000);
      Check_Bool ("cds_sub_has", True, R.Time.Has_Submilli);
      Check_Bool ("cds_sub_val", True, R.Time.Submilli = 500);
      Check_Bool ("cds_sub_length", True, R.Length = 9);
   end Test_CDS_With_Submilli;

   procedure Test_CDS_24Bit_Day is
      --  P-field: 0_100_0_1_00 = 0x44
      --  Day Length = 1 (24-bit)
      --  Day = 0x010000 = 65536
      Data : constant CCSDS.Byte_Array (0 .. 7) :=
        [16#44#,
         16#01#, 16#00#, 16#00#,
         16#00#, 16#00#, 16#00#, 16#00#];
      R : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data);
   begin
      TIO.Put_Line ("  CDS decode (24-bit day):");
      Check_Bool ("cds_24_status", True, R.Status = TC.OK);
      Check_Bool ("cds_24_day_len", True,
                  R.Time.Day_Len = TC.Day_24_Bit);
      Check_Bool ("cds_24_day", True, R.Time.Day = 65536);
      Check_Bool ("cds_24_length", True, R.Length = 8);
   end Test_CDS_24Bit_Day;

   procedure Test_CDS_Roundtrip is
      T : constant TC.CDS_Time :=
        (Epoch        => TC.CCSDS_Epoch,
         Day_Len      => TC.Day_16_Bit,
         Day          => 24855,
         Milliseconds => 43200000,
         Has_Submilli => True,
         Submilli     => 1000);
      Encoded : constant CCSDS.Byte_Array := TC.Encode_CDS (T);
      R : constant TC.CDS_Decode_Result := TC.Decode_CDS (Encoded);
   begin
      TIO.Put_Line ("  CDS roundtrip:");
      Check_Bool ("cds_rt_status", True, R.Status = TC.OK);
      Check_Bool ("cds_rt_day", True, R.Time.Day = T.Day);
      Check_Bool ("cds_rt_ms", True,
                  R.Time.Milliseconds = T.Milliseconds);
      Check_Bool ("cds_rt_sub", True,
                  R.Time.Submilli = T.Submilli);
      Check_Bool ("cds_rt_has_sub", True, R.Time.Has_Submilli);
   end Test_CDS_Roundtrip;

   procedure Test_CDS_Invalid_Pfield is
      --  P-field: 0_010_0_0_00 = 0x20 (Time Code ID = 010, not CDS)
      Data : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#20#, 16#00#, 16#01#, 16#00#, 16#00#, 16#00#, 16#00#];
      R : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data);
   begin
      TIO.Put_Line ("  CDS invalid P-field:");
      Check_Bool ("cds_bad_pf", True,
                  R.Status = TC.Err_Invalid_Pfield);
   end Test_CDS_Invalid_Pfield;

   procedure Test_CDS_Reserved_SubMS is
      --  P-field: 0_100_0_0_10 = 0x42 (CDS, Sub_MS = 10, reserved)
      Data_10 : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#42#, 16#00#, 16#01#, 16#00#, 16#00#, 16#00#, 16#00#];
      R_10 : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data_10);
      --  P-field: 0_100_0_0_11 = 0x43 (CDS, Sub_MS = 11, reserved)
      Data_11 : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#43#, 16#00#, 16#01#, 16#00#, 16#00#, 16#00#, 16#00#];
      R_11 : constant TC.CDS_Decode_Result := TC.Decode_CDS (Data_11);
   begin
      TIO.Put_Line ("  CDS reserved sub-ms encodings:");
      Check_Bool ("cds_sub_ms_10", True,
                  R_10.Status = TC.Err_Invalid_Pfield);
      Check_Bool ("cds_sub_ms_11", True,
                  R_11.Status = TC.Err_Invalid_Pfield);
   end Test_CDS_Reserved_SubMS;

begin
   TIO.Put_Line ("CCSDS Time Code Tests");
   TIO.Put_Line ("=====================");

   Test_CUC_Decode;
   Test_CUC_With_Fine;
   Test_CUC_Roundtrip;
   Test_CUC_Invalid_Pfield;
   Test_CUC_Min_Coarse;
   Test_CDS_Decode;
   Test_CDS_With_Submilli;
   Test_CDS_24Bit_Day;
   Test_CDS_Roundtrip;
   Test_CDS_Invalid_Pfield;
   Test_CDS_Reserved_SubMS;

   TIO.Put_Line ("=====================");
   TIO.Put_Line (Passes'Image & " passed," & Fails'Image & " failed");

   if Fails > 0 then
      TIO.Put_Line ("SOME TESTS FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else
      TIO.Put_Line ("ALL TESTS PASSED");
   end if;
end Test_Time_Codes;
