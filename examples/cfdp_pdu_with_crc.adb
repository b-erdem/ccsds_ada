--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  Example: CFDP PDU (CCSDS 727.0-B-5) with the optional two-byte CRC
--  trailer enabled.
--
--  Encodes a File Directive PDU with 2-byte entity IDs and a 2-byte
--  transaction sequence number, appends a big-endian CRC-16-CCITT-FALSE
--  trailer using `CCSDS.CFDP.Compute_PDU_CRC`, decodes the PDU, and
--  verifies the trailer.

with Ada.Text_IO;
with CCSDS;
with CCSDS.CFDP;
with CCSDS.CRC16;

procedure CFDP_PDU_With_CRC is
   package TIO renames Ada.Text_IO;
   package CF  renames CCSDS.CFDP;
   package CRC renames CCSDS.CRC16;

   use type CCSDS.SE_Offset;
   use type CF.CFDP_Decode_Status;

   Header : constant CF.CFDP_PDU_Header :=
     (Version         => CF.Current_CFDP_Version,
      PDU_Kind        => CF.File_Directive,
      Dir             => CF.Toward_Receiver,
      Trans_Mode      => CF.Acknowledged,
      CRC             => CF.CRC_Present,
      Large_File      => CF.Small_File,
      Data_Field_Len  => 4,  --  single-byte directive code + 3-byte body
      Seg_Control     => CF.Boundaries_Preserved,
      Entity_Len      => 2,
      Seg_Meta        => CF.Not_Present,
      Trans_Seq_Len   => 2,
      Source_Entity   => 16#0001#,
      Transaction_Seq => 16#1234#,
      Dest_Entity     => 16#0002#);

   Encoded_Header : constant CCSDS.Byte_Array := CF.Encode_PDU_Header (Header);
   Data_Field     : constant CCSDS.Byte_Array (0 .. 3) :=
     [16#04#, 16#DE#, 16#AD#, 16#00#];  --  EOF directive, stub contents

   --  Full PDU = header || data || CRC(header || data)
   PDU : CCSDS.Byte_Array
     (0 .. Encoded_Header'Length + Data_Field'Length + 1) := [others => 0];
begin
   PDU (0 .. Encoded_Header'Length - 1) := Encoded_Header;
   PDU (Encoded_Header'Length
        .. Encoded_Header'Length + Data_Field'Length - 1) := Data_Field;

   declare
      Body_Part : constant CCSDS.Byte_Array :=
        PDU (0 .. Encoded_Header'Length + Data_Field'Length - 1);
      CRC_Val : constant CRC.CRC16_Type := CF.Compute_PDU_CRC (Body_Part);
   begin
      CRC.Write_BE
        (CRC_Val,
         PDU (Encoded_Header'Length + Data_Field'Length),
         PDU (Encoded_Header'Length + Data_Field'Length + 1));
      TIO.Put_Line ("PDU length:" & PDU'Length'Image
                    & " (header" & Encoded_Header'Length'Image
                    & " + data" & Data_Field'Length'Image
                    & " + 2-byte CRC)");
      TIO.Put_Line ("Computed PDU CRC: 0x"
                    & Natural'Image (Natural (CRC_Val)));
   end;

   declare
      R : constant CF.CFDP_Decode_Result :=
        CF.Decode_PDU_Header (PDU);
   begin
      if R.Status = CF.OK then
         TIO.Put_Line ("Decoded header:");
         TIO.Put_Line ("  CRC flag         = " & R.Header.CRC'Image);
         TIO.Put_Line ("  Data_Field_Len   = " & R.Header.Data_Field_Len'Image);
         TIO.Put_Line ("  Source_Entity    = " & R.Header.Source_Entity'Image);
         TIO.Put_Line ("  Dest_Entity      = " & R.Header.Dest_Entity'Image);
         TIO.Put_Line ("  Transaction_Seq  = " & R.Header.Transaction_Seq'Image);
         TIO.Put_Line ("  Header consumed  =" & R.Header_Len'Image & " bytes");
      else
         TIO.Put_Line ("Header decode failed: " & R.Status'Image);
         return;
      end if;
   end;

   if CF.Verify_PDU_CRC (PDU) then
      TIO.Put_Line ("PDU CRC verification: OK");
   else
      TIO.Put_Line ("PDU CRC verification: UNEXPECTED FAIL");
   end if;
end CFDP_PDU_With_CRC;
