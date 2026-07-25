--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;
with CCSDS.CRC16;

package body CCSDS.AOS_Frames is

   pragma SPARK_Mode;

   -------------------
   -- Encode_Header --
   -------------------

   function Encode_Header (H : AOS_Frame_Header) return AOS_Header_Bytes is
      Result : AOS_Header_Bytes := [others => 0];

      --  Byte 0: [VV CCCCCC]
      --  Version (2 bits) | SCID high 6 bits
      V    : constant U8 := U8 (H.Version);
      SCID_Val : constant U8 := U8 (H.SCID);

      --  Byte 1: [CC VVVVVV]
      --  SCID low 2 bits | VCID (6 bits)
      VCID_Val : constant U8 := U8 (H.VCID);

      --  Bytes 2-4: Frame Count (24 bits, big-endian)
      FC   : constant Unsigned_32 := Unsigned_32 (H.Frame_Count);

      --  Byte 5: Signaling Field
      --  [R U 00 CCCC]
      R_Bit : constant U8 :=
        (if H.Signaling.Replay = Not_Replay then 0 else 1);
      U_Bit : constant U8 :=
        (if H.Signaling.Count_Usage = Nominal then 0 else 1);
      CC   : constant U8 := U8 (H.Signaling.Count_Cycle);
   begin
      Result (0) := Byte (Shift_Left (V, 6)
                          or Shift_Right (SCID_Val, 2));
      Result (1) := Byte (Shift_Left (SCID_Val and 16#03#, 6)
                          or VCID_Val);
      Result (2) := Byte (Shift_Right (FC, 16) and 16#FF#);
      Result (3) := Byte (Shift_Right (FC, 8) and 16#FF#);
      Result (4) := Byte (FC and 16#FF#);
      Result (5) := Byte (Shift_Left (R_Bit, 7)
                          or Shift_Left (U_Bit, 6)
                          or CC);
      return Result;
   end Encode_Header;

   -------------------
   -- Decode_Header --
   -------------------

   function Decode_Header (Data : Byte_Array) return AOS_Header_Decode_Result
   is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
      B2 : constant U8 := U8 (Data (Data'First + 2));
      B3 : constant U8 := U8 (Data (Data'First + 3));
      B4 : constant U8 := U8 (Data (Data'First + 4));
      B5 : constant U8 := U8 (Data (Data'First + 5));

      Version : constant Frame_Version_Number :=
        Frame_Version_Number (Shift_Right (B0, 6) and 16#03#);

      SCID_Val : constant Spacecraft_ID :=
        Spacecraft_ID (Shift_Left (B0 and 16#3F#, 2)
                       or Shift_Right (B1, 6));

      VCID_Val : constant Virtual_Channel_ID :=
        Virtual_Channel_ID (B1 and 16#3F#);

      FC : constant Frame_Count_Type :=
        Frame_Count_Type
          (Shift_Left (Unsigned_32 (B2), 16)
           or Shift_Left (Unsigned_32 (B3), 8)
           or Unsigned_32 (B4));

      R_Flag : constant Replay_Flag :=
        (if (Shift_Right (B5, 7) and 1) = 0
         then Not_Replay else Replay);

      U_Flag : constant VC_Count_Usage :=
        (if (Shift_Right (B5, 6) and 1) = 0
         then Nominal else Redundant);

      CC : constant VC_Count_Cycle :=
        VC_Count_Cycle (B5 and 16#0F#);

      --  Reserved spare bits 42-43 (bits 5:4 of byte 5) must be 00
      Spare : constant U8 := Shift_Right (B5, 4) and 16#03#;

      H : constant AOS_Frame_Header :=
        (Version     => Version,
         SCID        => SCID_Val,
         VCID        => VCID_Val,
         Frame_Count => FC,
         Signaling   => (Replay      => R_Flag,
                         Count_Usage => U_Flag,
                         Count_Cycle => CC));
   begin
      if Version /= AOS_Version then
         return (Status => Err_Invalid_Version, Header => H);
      end if;
      if Spare /= 0 then
         return (Status => Err_Reserved_Spare, Header => H);
      end if;
      return (Status => OK, Header => H);
   end Decode_Header;

   ---------------------
   -- Is_Valid_Frame --
   ---------------------

   function Is_Valid_Frame (Data : Byte_Array) return Boolean is
   begin
      if Data'Length < AOS_Header_Size then
         return False;
      end if;
      declare
         B0 : constant U8 := U8 (Data (Data'First));
         B5 : constant U8 := U8 (Data (Data'First + 5));
         Version : constant U8 := Shift_Right (B0, 6) and 16#03#;
         Spare   : constant U8 := Shift_Right (B5, 4) and 16#03#;
      begin
         return Version = U8 (AOS_Version) and then Spare = 0;
      end;
   end Is_Valid_Frame;

   ------------------
   -- Extract_SCID --
   ------------------

   function Extract_SCID (Data : Byte_Array) return Spacecraft_ID is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
   begin
      return Spacecraft_ID
        (Shift_Left (B0 and 16#3F#, 2) or Shift_Right (B1, 6));
   end Extract_SCID;

   ------------------
   -- Extract_VCID --
   ------------------

   function Extract_VCID (Data : Byte_Array) return Virtual_Channel_ID is
      B1 : constant U8 := U8 (Data (Data'First + 1));
   begin
      return Virtual_Channel_ID (B1 and 16#3F#);
   end Extract_VCID;

   ------------------
   -- Compute_FECF --
   ------------------

   function Compute_FECF (Frame_Body : Byte_Array)
     return Interfaces.Unsigned_16
   is
   begin
      return Interfaces.Unsigned_16 (CCSDS.CRC16.Compute (Frame_Body));
   end Compute_FECF;

   -----------------
   -- Verify_FECF --
   -----------------

   function Verify_FECF (Full : Byte_Array) return Boolean is
     (CCSDS.CRC16.Verify_Trailer (Full));

end CCSDS.AOS_Frames;
