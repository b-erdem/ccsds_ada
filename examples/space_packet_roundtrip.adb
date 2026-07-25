--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  Example: build a CCSDS Space Packet (CCSDS 133.0-B-1), then parse it
--  back.
--
--  Runs `Encode_Packet` on a synthetic TM packet with APID 42 and a 4-byte
--  payload, hex-dumps the resulting wire bytes, then calls `Decode_Packet`
--  on them and prints every field the primary header exposes.

with Ada.Text_IO;
with Interfaces;
with CCSDS;
with CCSDS.Space_Packets;

procedure Space_Packet_Roundtrip is
   package TIO renames Ada.Text_IO;
   package SP  renames CCSDS.Space_Packets;

   use type Interfaces.Unsigned_8;
   use type CCSDS.SE_Offset;
   use type CCSDS.Decode_Status;

   Header : constant CCSDS.Space_Packet_Header :=
     (Version     => CCSDS.Current_Version,
      Packet_Type => CCSDS.Telemetry,
      Sec_Header  => CCSDS.Absent,
      App_Id      => 42,
      Seq_Flags   => CCSDS.Standalone,
      Seq_Count   => 1,
      Data_Length => 3);   --  N-1 encoding: Payload'Length = 4

   Payload : constant CCSDS.Byte_Array (0 .. 3) :=
     [16#DE#, 16#AD#, 16#BE#, 16#EF#];

   Packet : constant CCSDS.Byte_Array := SP.Encode_Packet (Header, Payload);

begin
   TIO.Put_Line ("Encoded packet (" & Packet'Length'Image & " bytes):");
   TIO.Put ("  ");
   for I in Packet'Range loop
      declare
         Hex : String := "00";
         Val : constant Interfaces.Unsigned_8 :=
           Interfaces.Unsigned_8 (Packet (I));
         Digits_Hex : constant String := "0123456789ABCDEF";
      begin
         Hex (1) := Digits_Hex (Natural (Val / 16) + 1);
         Hex (2) := Digits_Hex (Natural (Val mod 16) + 1);
         TIO.Put (Hex & " ");
      end;
   end loop;
   TIO.New_Line;

   declare
      R : constant CCSDS.Packet_Decode_Result := SP.Decode_Packet (Packet);
   begin
      if R.Status /= CCSDS.OK then
         TIO.Put_Line ("Decode failed: " & R.Status'Image);
         return;
      end if;

      TIO.Put_Line ("Decoded header:");
      TIO.Put_Line ("  Version     = " & R.Header.Version'Image);
      TIO.Put_Line ("  Packet_Type = " & R.Header.Packet_Type'Image);
      TIO.Put_Line ("  Sec_Header  = " & R.Header.Sec_Header'Image);
      TIO.Put_Line ("  App_Id      = " & R.Header.App_Id'Image);
      TIO.Put_Line ("  Seq_Flags   = " & R.Header.Seq_Flags'Image);
      TIO.Put_Line ("  Seq_Count   = " & R.Header.Seq_Count'Image);
      TIO.Put_Line ("  Data_Length = " & R.Header.Data_Length'Image
                    & "  (payload is "
                    & CCSDS.SE_Offset'Image
                        (CCSDS.SE_Offset (R.Header.Data_Length) + 1)
                    & " byte(s))");
      TIO.Put_Line ("  Data range  ="
                    & R.Data_First'Image
                    & " .."
                    & R.Data_Last'Image);
   end;
end Space_Packet_Roundtrip;
