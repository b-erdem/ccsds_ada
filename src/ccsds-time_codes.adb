--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;

package body CCSDS.Time_Codes is

   pragma SPARK_Mode;

   ----------------
   -- Decode_CUC --
   ----------------

   function Decode_CUC (Data : Byte_Array) return CUC_Decode_Result is
      P : constant U8 := U8 (Data (Data'First));

      --  P-field format for CUC (CCSDS 301.0-B-4 Section 3.2):
      --  Bit 7: P-field extension (0 = no extension)
      --  Bits 6-4: Time code ID (001 = Level 1 agency, 010 = Level 2)
      --  Bits 3-2: Number of coarse octets - 1 (0..3 => 1..4)
      --  Bits 1-0: Number of fine octets (0..3)

      P_Ext    : constant U8 := Shift_Right (P, 7) and 1;
      TC_ID    : constant U8 := Shift_Right (P, 4) and 16#07#;
      Coarse_N : constant U8 := Shift_Right (P, 2) and 16#03#;
      Fine_N   : constant U8 := P and 16#03#;
   begin
      --  We only handle non-extended P-field and CUC time codes (ID=001,010)
      if P_Ext /= 0 or else (TC_ID /= 1 and TC_ID /= 2) then
         return (Status => Err_Invalid_Pfield,
                 Time   => (others => <>),
                 Length => 0);
      end if;

      declare
         C_Len : constant CUC_Coarse_Octets :=
           CUC_Coarse_Octets (Coarse_N + 1);
         F_Len : constant CUC_Fine_Octets :=
           CUC_Fine_Octets (Fine_N);
         Total : constant SE_Offset :=
           1 + SE_Offset (C_Len) + SE_Offset (F_Len);
      begin
         if Data'Length < Total then
            return (Status => Err_Truncated,
                    Time   => (others => <>),
                    Length => 0);
         end if;

         declare
            TC : constant CUC_Time_Code_ID :=
              CUC_Time_Code_ID (TC_ID);
            R : constant CUC_Decode_Result := Decode_CUC_Implicit
              (Data     => Data (Data'First + 1 .. Data'Last),
               Preamble => (Time_Code  => TC,
                            Coarse_Len => C_Len,
                            Fine_Len   => F_Len));
         begin
            --  Add 1 for the P-field byte. R.Length is at most 7
            --  (4 coarse + 3 fine), so +1 cannot overflow.
            return (Status => R.Status,
                    Time   => R.Time,
                    Length => R.Length + 1);
         end;
      end;
   end Decode_CUC;

   ---------------------------
   -- Decode_CUC_Implicit --
   ---------------------------

   function Decode_CUC_Implicit
     (Data     : Byte_Array;
      Preamble : CUC_Preamble) return CUC_Decode_Result
   is
      Coarse : Unsigned_32 := 0;
      Fine   : Unsigned_32 := 0;
      Pos    : SE_Offset := Data'First;
   begin
      --  Read coarse time bytes (big-endian)
      for I in 1 .. Preamble.Coarse_Len loop
         Coarse := Shift_Left (Coarse, 8) or Unsigned_32 (Data (Pos));
         Pos := Pos + 1;
         pragma Loop_Invariant (Pos = Data'First + SE_Offset (I));
      end loop;

      --  Read fine time bytes (big-endian)
      for I in 1 .. Preamble.Fine_Len loop
         Fine := Shift_Left (Fine, 8) or Unsigned_32 (Data (Pos));
         Pos := Pos + 1;
         pragma Loop_Invariant
           (Pos = Data'First + SE_Offset (Preamble.Coarse_Len)
                + SE_Offset (I));
      end loop;

      return (Status => OK,
              Time   => (Preamble => Preamble,
                         Coarse   => Coarse,
                         Fine     => Fine),
              Length => SE_Offset (Preamble.Coarse_Len) +
                        SE_Offset (Preamble.Fine_Len));
   end Decode_CUC_Implicit;

   -------------------------
   -- Encode_CUC_Pfield --
   -------------------------

   function Encode_CUC_Pfield (P : CUC_Preamble) return Byte is
      --  P-field: 0_TTT_CC_FF
      --  Extension = 0, TTT = Time Code ID (1 or 2)
      --  CC = Coarse_Len - 1, FF = Fine_Len
      T : constant U8 := U8 (P.Time_Code);
      C : constant U8 := U8 (P.Coarse_Len) - 1;
      F : constant U8 := U8 (P.Fine_Len);
   begin
      return Byte (Shift_Left (T, 4)
                   or Shift_Left (C, 2)
                   or F);
   end Encode_CUC_Pfield;

   ----------------
   -- Encode_CUC --
   ----------------

   function Encode_CUC (T : CUC_Time) return Byte_Array is
      Total : constant SE_Offset :=
        1 + SE_Offset (T.Preamble.Coarse_Len) +
        SE_Offset (T.Preamble.Fine_Len);
      Result : Byte_Array (0 .. Total - 1) := [others => 0];
      Pos    : SE_Offset := 1;
      C_Val  : Unsigned_32 := T.Coarse;
      F_Val  : Unsigned_32 := T.Fine;
   begin
      Result (0) := Encode_CUC_Pfield (T.Preamble);

      --  Write coarse bytes (big-endian)
      for I in reverse 1 .. T.Preamble.Coarse_Len loop
         Result (Pos + SE_Offset (I) - 1) := Byte (C_Val and 16#FF#);
         C_Val := Shift_Right (C_Val, 8);
         pragma Loop_Invariant (Pos = 1);
      end loop;
      Pos := Pos + SE_Offset (T.Preamble.Coarse_Len);

      --  Write fine bytes (big-endian)
      for I in reverse 1 .. T.Preamble.Fine_Len loop
         Result (Pos + SE_Offset (I) - 1) := Byte (F_Val and 16#FF#);
         F_Val := Shift_Right (F_Val, 8);
         pragma Loop_Invariant (Pos = 1 + SE_Offset (T.Preamble.Coarse_Len));
      end loop;

      return Result;
   end Encode_CUC;

   ----------------
   -- Decode_CDS --
   ----------------

   function Decode_CDS (Data : Byte_Array) return CDS_Decode_Result is
      P : constant U8 := U8 (Data (Data'First));

      --  P-field format for CDS (CCSDS 301.0-B-4 Section 3.3):
      --  Bit 7: P-field extension (0 = no extension)
      --  Bits 6-4: Time code ID (100 = CDS)
      --  Bit 3: Epoch (0 = CCSDS 1958, 1 = agency-defined)
      --  Bit 2: Day segment length (0 = 16-bit, 1 = 24-bit)
      --  Bits 1-0: Sub-millisecond resolution
      --            00 = none, 01 = microseconds, 10 = picoseconds (unsupported),
      --            11 = reserved

      P_Ext  : constant U8 := Shift_Right (P, 7) and 1;
      TC_ID  : constant U8 := Shift_Right (P, 4) and 16#07#;
      Ep_Bit : constant U8 := Shift_Right (P, 3) and 1;
      DL_Bit : constant U8 := Shift_Right (P, 2) and 1;
      Sub_MS : constant U8 := P and 16#03#;
   begin
      if P_Ext /= 0 or else TC_ID /= 4 or else Sub_MS >= 2 then
         return (Status => Err_Invalid_Pfield,
                 Time   => (others => <>),
                 Length => 0);
      end if;

      declare
         Epoch_Val   : constant CDS_Epoch :=
           (if Ep_Bit = 0 then CCSDS_Epoch else Agency_Defined);
         Day_Len_Val : constant CDS_Day_Length :=
           (if DL_Bit = 0 then Day_16_Bit else Day_24_Bit);
         Has_Sub     : constant Boolean := Sub_MS = 1;
         Day_Bytes   : constant SE_Offset :=
           (if Day_Len_Val = Day_16_Bit then 2 else 3);
         Total       : constant SE_Offset :=
           1 + Day_Bytes + 4 + (if Has_Sub then 2 else 0);
      begin
         if Data'Length < Total then
            return (Status => Err_Truncated,
                    Time   => (others => <>),
                    Length => 0);
         end if;

         declare
            Pos : SE_Offset := Data'First + 1;
            Day : Unsigned_32;
            MS  : Unsigned_32;
            Sub : Unsigned_16 := 0;
         begin
            --  Read day (2 or 3 bytes, big-endian)
            if Day_Len_Val = Day_24_Bit then
               Day := Shift_Left (Unsigned_32 (Data (Pos)), 16)
                      or Shift_Left (Unsigned_32 (Data (Pos + 1)), 8)
                      or Unsigned_32 (Data (Pos + 2));
               Pos := Pos + 3;
            else
               Day := Shift_Left (Unsigned_32 (Data (Pos)), 8)
                      or Unsigned_32 (Data (Pos + 1));
               Pos := Pos + 2;
            end if;

            --  Read milliseconds (4 bytes, big-endian)
            MS := Shift_Left (Unsigned_32 (Data (Pos)), 24)
                  or Shift_Left (Unsigned_32 (Data (Pos + 1)), 16)
                  or Shift_Left (Unsigned_32 (Data (Pos + 2)), 8)
                  or Unsigned_32 (Data (Pos + 3));
            Pos := Pos + 4;

            if MS > CDS_Max_Milliseconds then
               return (Status => Err_Invalid_Time,
                       Time   => (others => <>),
                       Length => 0);
            end if;

            --  Read optional sub-milliseconds (2 bytes)
            if Has_Sub then
               Sub := Shift_Left (Unsigned_16 (Data (Pos)), 8)
                      or Unsigned_16 (Data (Pos + 1));
            end if;

            return (Status => OK,
                    Time   => (Epoch        => Epoch_Val,
                               Day_Len      => Day_Len_Val,
                               Day          => Day,
                               Milliseconds => MS,
                               Has_Submilli => Has_Sub,
                               Submilli     => Sub),
                    Length => Total);
         end;
      end;
   end Decode_CDS;

   -------------------------
   -- Encode_CDS_Pfield --
   -------------------------

   function Encode_CDS_Pfield (T : CDS_Time) return Byte is
      --  P-field: 0_100_E_D_SS
      E  : constant U8 :=
        (if T.Epoch = CCSDS_Epoch then 0 else 1);
      D  : constant U8 :=
        (if T.Day_Len = Day_16_Bit then 0 else 1);
      SS : constant U8 :=
        (if T.Has_Submilli then 1 else 0);
   begin
      return Byte (Shift_Left (U8 (4), 4)
                   or Shift_Left (E, 3)
                   or Shift_Left (D, 2)
                   or SS);
   end Encode_CDS_Pfield;

   ----------------
   -- Encode_CDS --
   ----------------

   function Encode_CDS (T : CDS_Time) return Byte_Array is
      Day_Bytes : constant SE_Offset :=
        (if T.Day_Len = Day_16_Bit then 2 else 3);
      Sub_Bytes : constant SE_Offset :=
        (if T.Has_Submilli then 2 else 0);
      Total     : constant SE_Offset := 1 + Day_Bytes + 4 + Sub_Bytes;
      Result    : Byte_Array (0 .. Total - 1) := [others => 0];
      Pos       : SE_Offset := 1;
   begin
      Result (0) := Encode_CDS_Pfield (T);

      --  Write day (big-endian)
      if T.Day_Len = Day_24_Bit then
         Result (Pos)     := Byte (Shift_Right (T.Day, 16) and 16#FF#);
         Result (Pos + 1) := Byte (Shift_Right (T.Day, 8) and 16#FF#);
         Result (Pos + 2) := Byte (T.Day and 16#FF#);
         Pos := Pos + 3;
      else
         Result (Pos)     := Byte (Shift_Right (T.Day, 8) and 16#FF#);
         Result (Pos + 1) := Byte (T.Day and 16#FF#);
         Pos := Pos + 2;
      end if;

      --  Write milliseconds (4 bytes, big-endian)
      Result (Pos)     := Byte (Shift_Right (T.Milliseconds, 24) and 16#FF#);
      Result (Pos + 1) := Byte (Shift_Right (T.Milliseconds, 16) and 16#FF#);
      Result (Pos + 2) := Byte (Shift_Right (T.Milliseconds, 8) and 16#FF#);
      Result (Pos + 3) := Byte (T.Milliseconds and 16#FF#);
      Pos := Pos + 4;

      --  Write optional sub-milliseconds
      if T.Has_Submilli then
         Result (Pos)     := Byte (Shift_Right (T.Submilli, 8) and 16#FF#);
         Result (Pos + 1) := Byte (T.Submilli and 16#FF#);
      end if;

      return Result;
   end Encode_CDS;

end CCSDS.Time_Codes;
