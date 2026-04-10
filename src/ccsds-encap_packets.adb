--  Copyright (C) 2025 Baris Erdem <baris@erdem.dev>
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;

package body CCSDS.Encap_Packets is

   pragma SPARK_Mode;

   --  Length_Of_Length to 3-bit encoding
   function LOL_To_Bits (L : Length_Of_Length) return U8 is
     (case L is
         when LOL_Variable => 0,
         when LOL_1        => 1,
         when LOL_2        => 2,
         when LOL_4        => 4);

   --  Check if a 3-bit LOL encoding is valid (0, 1, 2, or 4).
   function Is_Valid_LOL (B : U8) return Boolean is
     (B = 0 or B = 1 or B = 2 or B = 4);

   --  3-bit encoding to Length_Of_Length (only valid values)
   function Bits_To_LOL (B : U8) return Length_Of_Length is
     (case B is
         when 1      => LOL_1,
         when 2      => LOL_2,
         when 4      => LOL_4,
         when others => LOL_Variable)
     with Pre => Is_Valid_LOL (B);

   -------------------
   -- Encode_Header --
   -------------------

   function Encode_Header (H : Encap_Packet_Header) return Encap_Header_Bytes
   is
      Result : Encap_Header_Bytes := [others => 0];

      --  Byte 0: [VVV PPPP L]
      --  Version (3 bits) = 111 | Protocol ID (4 bits) | LOL high bit
      V    : constant U8 := U8 (Encap_Version);
      P    : constant U8 := U8 (H.Protocol);
      LOL  : constant U8 := LOL_To_Bits (H.Len_Of_Len);

      --  Byte 1: [LL UUUU EE]
      --  LOL low 2 bits | User Defined (4 bits) | Proto Extension (2 bits)
      UD   : constant U8 := U8 (H.User_Defined);
      PE   : constant U8 := U8 (H.Proto_Ext);

      --  Bytes 2-3: CCSDS Defined Field (16 bits)
      CF_H : constant U8 := U8 (Shift_Right (H.CCSDS_Field, 8));
      CF_L : constant U8 := U8 (H.CCSDS_Field and 16#FF#);
   begin
      Result (0) := Byte (Shift_Left (V, 5)
                          or Shift_Left (P, 1)
                          or (Shift_Right (LOL, 2) and 1));
      Result (1) := Byte (Shift_Left (LOL and 16#03#, 6)
                          or Shift_Left (UD, 2)
                          or PE);
      Result (2) := Byte (CF_H);
      Result (3) := Byte (CF_L);
      return Result;
   end Encode_Header;

   -------------------
   -- Decode_Header --
   -------------------

   function Decode_Header (Data : Byte_Array) return Encap_Decode_Result is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
      B2 : constant U8 := U8 (Data (Data'First + 2));
      B3 : constant U8 := U8 (Data (Data'First + 3));

      Version : constant U8 := Shift_Right (B0, 5) and 16#07#;
      Proto   : constant Encap_Protocol_ID :=
        Encap_Protocol_ID (Shift_Right (B0, 1) and 16#0F#);
      LOL_Val : constant U8 :=
        Shift_Left (B0 and 16#01#, 2) or Shift_Right (B1, 6);
      UD      : constant User_Defined_Field :=
        User_Defined_Field (Shift_Right (B1, 2) and 16#0F#);
      PE      : constant Protocol_ID_Extension :=
        Protocol_ID_Extension (B1 and 16#03#);
      CF      : constant U16 :=
        Shift_Left (U16 (B2), 8) or U16 (B3);

   begin
      if Version /= U8 (Encap_Version) then
         return (Status => Err_Invalid_Version,
                 Header => (others => <>));
      end if;
      if not Is_Valid_LOL (LOL_Val) then
         return (Status => Err_Reserved_LOL,
                 Header => (others => <>));
      end if;
      return (Status => OK,
              Header => (Protocol     => Proto,
                         Len_Of_Len   => Bits_To_LOL (LOL_Val),
                         User_Defined => UD,
                         Proto_Ext    => PE,
                         CCSDS_Field  => CF));
   end Decode_Header;

   ---------------------
   -- Is_Encap_Packet --
   ---------------------

   function Is_Encap_Packet (Data : Byte_Array) return Boolean is
      B0 : constant U8 := U8 (Data (Data'First));
   begin
      return (Shift_Right (B0, 5) and 16#07#) = U8 (Encap_Version);
   end Is_Encap_Packet;

end CCSDS.Encap_Packets;
