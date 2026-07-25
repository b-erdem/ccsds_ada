--  Copyright (C) 2026 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

package body CCSDS.CRC16 is

   pragma SPARK_Mode;

   Polynomial : constant CRC16_Type := 16#1021#;

   --  Internal: fold a single byte into a running CRC register.
   --  Factored out of Update so the body can be exposed inline while
   --  still being verifiable by the prover.
   function Fold_Byte (CRC : CRC16_Type; B : Byte) return CRC16_Type
     with Post => Fold_Byte'Result in CRC16_Type'Range;

   function Fold_Byte (CRC : CRC16_Type; B : Byte) return CRC16_Type is
      R : CRC16_Type := CRC;
   begin
      --  XOR the byte into the high byte of the register.
      R := R xor Interfaces.Shift_Left (CRC16_Type (U8 (B)), 8);

      for I in 1 .. 8 loop
         pragma Loop_Invariant (R in CRC16_Type'Range);
         if (R and 16#8000#) /= 0 then
            R := Interfaces.Shift_Left (R, 1) xor Polynomial;
         else
            R := Interfaces.Shift_Left (R, 1);
         end if;
      end loop;

      return R;
   end Fold_Byte;

   ------------
   -- Update --
   ------------

   function Update (CRC : CRC16_Type; B : Byte) return CRC16_Type is
     (Fold_Byte (CRC, B));

   -------------
   -- Compute --
   -------------

   function Compute (Data : Byte_Array) return CRC16_Type is
      R : CRC16_Type := Initial_Value;
   begin
      for I in Data'Range loop
         pragma Loop_Invariant (R in CRC16_Type'Range);
         R := Fold_Byte (R, Data (I));
      end loop;
      return R;
   end Compute;

   --------------
   -- Write_BE --
   --------------

   procedure Write_BE
     (CRC      : CRC16_Type;
      Out_High : out Byte;
      Out_Low  : out Byte) is
   begin
      Out_High := Byte (Interfaces.Shift_Right (CRC, 8) and 16#FF#);
      Out_Low  := Byte (CRC and 16#FF#);
   end Write_BE;

   -------------
   -- Read_BE --
   -------------

   function Read_BE (High, Low : Byte) return CRC16_Type is
     (Interfaces.Shift_Left (CRC16_Type (U8 (High)), 8)
        or CRC16_Type (U8 (Low)));

   ---------------------
   -- Verify_Trailer  --
   ---------------------

   function Verify_Trailer (Full : Byte_Array) return Boolean is
      Payload_Last : constant SE_Offset := Full'Last - 2;
      High         : constant Byte := Full (Full'Last - 1);
      Low          : constant Byte := Full (Full'Last);
      Expected     : constant CRC16_Type := Read_BE (High, Low);
      Actual       : CRC16_Type;
   begin
      if Full'Length = 2 then
         --  No payload; trailer is the CRC of the empty buffer.
         Actual := Initial_Value;
      else
         Actual := Compute (Full (Full'First .. Payload_Last));
      end if;
      return Actual = Expected;
   end Verify_Trailer;

end CCSDS.CRC16;
