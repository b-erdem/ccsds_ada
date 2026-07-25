--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  Example: encode and decode a CCSDS Unsegmented Time Code (CUC).
--
--  Covers both forms:
--    1. With P-field, so the encoded bytes are self-describing.
--    2. Implicit preamble, where sender and receiver have agreed on the
--       coarse / fine octet counts out of band.

with Ada.Text_IO;
with CCSDS;
with CCSDS.Time_Codes;

procedure CUC_Time_Roundtrip is
   package TIO renames Ada.Text_IO;
   package TC  renames CCSDS.Time_Codes;

   use type CCSDS.SE_Offset;
   use type TC.CUC_Decode_Status;

   Original : constant TC.CUC_Time :=
     (Preamble => (Time_Code  => TC.CUC_CCSDS_Epoch,
                   Coarse_Len => 4,
                   Fine_Len   => 2),
      Coarse   => 1_000_000,
      Fine     => 32_768);

   Encoded : constant CCSDS.Byte_Array := TC.Encode_CUC (Original);

begin
   TIO.Put_Line ("CUC encoded length:" & Encoded'Length'Image & " bytes");
   --  1 byte P-field + 4 coarse + 2 fine = 7 bytes.

   --  Explicit P-field decode (recovers the preamble from the stream).
   declare
      R : constant TC.CUC_Decode_Result := TC.Decode_CUC (Encoded);
   begin
      if R.Status /= TC.OK then
         TIO.Put_Line ("Explicit decode failed: " & R.Status'Image);
         return;
      end if;
      TIO.Put_Line ("Explicit P-field decode:");
      TIO.Put_Line ("  Time_Code  = " & R.Time.Preamble.Time_Code'Image);
      TIO.Put_Line ("  Coarse_Len = " & R.Time.Preamble.Coarse_Len'Image);
      TIO.Put_Line ("  Fine_Len   = " & R.Time.Preamble.Fine_Len'Image);
      TIO.Put_Line ("  Coarse     = " & R.Time.Coarse'Image);
      TIO.Put_Line ("  Fine       = " & R.Time.Fine'Image);
   end;

   --  Implicit decode: skip the P-field and decode coarse || fine only.
   declare
      T_Field : constant CCSDS.Byte_Array :=
        Encoded (Encoded'First + 1 .. Encoded'Last);
      R : constant TC.CUC_Decode_Result :=
        TC.Decode_CUC_Implicit (T_Field, Original.Preamble);
   begin
      TIO.Put_Line ("Implicit (pre-agreed preamble) decode:");
      TIO.Put_Line ("  Coarse     = " & R.Time.Coarse'Image);
      TIO.Put_Line ("  Fine       = " & R.Time.Fine'Image);
   end;
end CUC_Time_Roundtrip;
