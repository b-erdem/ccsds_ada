--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;

package body CCSDS.Space_Packets is

   pragma SPARK_Mode;

   -------------------
   -- Encode_Header --
   -------------------

   function Encode_Header (H : Space_Packet_Header) return Header_Bytes is
      Result : Header_Bytes := [others => 0];

      --  Byte 0: [VVV T S AAA]
      --    Version (3 bits) | Type (1 bit) | SecHdr (1 bit) | APID high (3)
      V   : constant U8 := U8 (H.Version);
      T   : constant U8 := Packet_Type_To_Bit (H.Packet_Type);
      S   : constant U8 := Sec_Header_To_Bit (H.Sec_Header);
      A16 : constant U16 := U16 (H.App_Id);
      A_H : constant U8 := U8 (Shift_Right (A16, 8) and 16#07#);
      A_L : constant U8 := U8 (A16 and 16#FF#);

      --  Byte 2-3: [FF CCCCCC] [CCCCCCCC]
      SF  : constant U8 := Seq_Flag_To_Bits (H.Seq_Flags);
      SC  : constant U16 := U16 (H.Seq_Count);
      SC_H : constant U8 := U8 (Shift_Right (SC, 8) and 16#3F#);
      SC_L : constant U8 := U8 (SC and 16#FF#);

      --  Byte 4-5: Data Length (16 bits, big-endian)
      DL  : constant U16 := U16 (H.Data_Length);
      DL_H : constant U8 := U8 (Shift_Right (DL, 8));
      DL_L : constant U8 := U8 (DL and 16#FF#);
   begin
      Result (0) := Byte (Shift_Left (V, 5)
                          or Shift_Left (T, 4)
                          or Shift_Left (S, 3)
                          or A_H);
      Result (1) := Byte (A_L);
      Result (2) := Byte (Shift_Left (SF, 6) or SC_H);
      Result (3) := Byte (SC_L);
      Result (4) := Byte (DL_H);
      Result (5) := Byte (DL_L);
      return Result;
   end Encode_Header;

   -------------------
   -- Decode_Header --
   -------------------

   function Decode_Header (Data : Byte_Array) return Header_Decode_Result is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
      B2 : constant U8 := U8 (Data (Data'First + 2));
      B3 : constant U8 := U8 (Data (Data'First + 3));
      B4 : constant U8 := U8 (Data (Data'First + 4));
      B5 : constant U8 := U8 (Data (Data'First + 5));

      Version : constant Packet_Version_Number :=
        Packet_Version_Number (Shift_Right (B0, 5) and 16#07#);

      P_Type : constant Packet_Type_Id :=
        Bit_To_Packet_Type (Shift_Right (B0, 4) and 16#01#);

      Sec_Hdr : constant Secondary_Header_Flag :=
        Bit_To_Sec_Header (Shift_Right (B0, 3) and 16#01#);

      App_Id : constant APID_Type :=
        APID_Type (Shift_Left (U16 (B0 and 16#07#), 8) or U16 (B1));

      S_Flags : constant Sequence_Flag :=
        Bits_To_Seq_Flag (Shift_Right (B2, 6) and 16#03#);

      S_Count : constant Sequence_Count_Type :=
        Sequence_Count_Type
          (Shift_Left (U16 (B2 and 16#3F#), 8) or U16 (B3));

      D_Length : constant Data_Length_Type :=
        Data_Length_Type (Shift_Left (U16 (B4), 8) or U16 (B5));

      H : constant Space_Packet_Header :=
        (Version     => Version,
         Packet_Type => P_Type,
         Sec_Header  => Sec_Hdr,
         App_Id      => App_Id,
         Seq_Flags   => S_Flags,
         Seq_Count   => S_Count,
         Data_Length  => D_Length);
   begin
      if Version /= Current_Version then
         return (Status => Err_Invalid_Version, Header => H);
      end if;
      return (Status => OK, Header => H);
   end Decode_Header;

   ---------------------
   -- Is_Valid_Packet --
   ---------------------

   function Is_Valid_Packet (Data : Byte_Array) return Boolean is
   begin
      --  Must have at least a primary header
      if Data'Length < Header_Size then
         return False;
      end if;

      --  Check version number (must be 0 per CCSDS 133.0-B-1)
      declare
         B0 : constant U8 := U8 (Data (Data'First));
         Version : constant U8 := Shift_Right (B0, 5) and 16#07#;
      begin
         if Version /= U8 (Current_Version) then
            return False;
         end if;
      end;

      --  Check data length matches buffer
      declare
         B4 : constant U8 := U8 (Data (Data'First + 4));
         B5 : constant U8 := U8 (Data (Data'First + 5));
         DL : constant U16 := Shift_Left (U16 (B4), 8) or U16 (B5);
         Expected : constant SE_Offset :=
           SE_Offset (DL) + SE_Offset (Header_Size) + 1;
      begin
         return Data'Length >= Expected;
      end;
   end Is_Valid_Packet;

   ------------------
   -- Extract_APID --
   ------------------

   function Extract_APID (Data : Byte_Array) return APID_Type is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
   begin
      return APID_Type (Shift_Left (U16 (B0 and 16#07#), 8) or U16 (B1));
   end Extract_APID;

   -----------------------
   -- Extract_Seq_Count --
   -----------------------

   function Extract_Seq_Count (Data : Byte_Array) return Sequence_Count_Type is
      B2 : constant U8 := U8 (Data (Data'First + 2));
      B3 : constant U8 := U8 (Data (Data'First + 3));
   begin
      return Sequence_Count_Type
        (Shift_Left (U16 (B2 and 16#3F#), 8) or U16 (B3));
   end Extract_Seq_Count;

   --------------------------
   -- Extract_Packet_Type --
   --------------------------

   function Extract_Packet_Type (Data : Byte_Array) return Packet_Type_Id is
      B0 : constant U8 := U8 (Data (Data'First));
   begin
      return Bit_To_Packet_Type (Shift_Right (B0, 4) and 16#01#);
   end Extract_Packet_Type;

   -----------------------
   -- Extract_Seq_Flags --
   -----------------------

   function Extract_Seq_Flags (Data : Byte_Array) return Sequence_Flag is
      B2 : constant U8 := U8 (Data (Data'First + 2));
   begin
      return Bits_To_Seq_Flag (Shift_Right (B2, 6) and 16#03#);
   end Extract_Seq_Flags;

   -------------------
   -- Encode_Packet --
   -------------------

   function Encode_Packet
     (H       : Space_Packet_Header;
      Payload : Byte_Array) return Byte_Array
   is
      Hdr : constant Header_Bytes := Encode_Header (H);
      Result : Byte_Array
        (0 .. SE_Offset (Header_Size) + Payload'Length - 1) :=
        [others => 0];
   begin
      Result (0 .. 5) := Hdr;
      Result (SE_Offset (Header_Size) .. Result'Last) := Payload;
      return Result;
   end Encode_Packet;

   -------------------
   -- Decode_Packet --
   -------------------

   function Decode_Packet (Data : Byte_Array) return Packet_Decode_Result is
   begin
      if Data'Length < Header_Size then
         return (Status     => Err_Truncated,
                 Header     => (others => <>),
                 Data_First => 0,
                 Data_Last  => 0);
      end if;

      declare
         HR : constant Header_Decode_Result := Decode_Header (Data);
      begin
         if HR.Status /= OK then
            return (Status     => HR.Status,
                    Header     => HR.Header,
                    Data_First => 0,
                    Data_Last  => 0);
         end if;

         declare
            D_Len    : constant SE_Offset :=
              SE_Offset (HR.Header.Data_Length);
            Expected : constant SE_Offset :=
              D_Len + SE_Offset (Header_Size) + 1;
         begin
            if Data'Length < Expected then
               return (Status     => Err_Data_Truncated,
                       Header     => HR.Header,
                       Data_First => 0,
                       Data_Last  => 0);
            end if;

            --  At this point Data'Length >= Expected, so
            --  Data'First + Header_Size + D_Len <= Data'Last
            declare
               D_First : constant SE_Offset :=
                 Data'First + SE_Offset (Header_Size);
               D_Last  : constant SE_Offset := D_First + D_Len;
            begin
               return (Status     => OK,
                       Header     => HR.Header,
                       Data_First => D_First,
                       Data_Last  => D_Last);
            end;
         end;
      end;
   end Decode_Packet;

end CCSDS.Space_Packets;
