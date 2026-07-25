--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;
with CCSDS.CRC16;

package body CCSDS.CFDP is

   pragma SPARK_Mode;

   --  Read N bytes (1..8) big-endian from Data starting at Pos
   --  into a 64-bit value.
   function Read_Variable_Int
     (Data : Byte_Array;
      Pos  : SE_Offset;
      Len  : Positive) return Unsigned_64
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Len in 1 .. 8
       and then Pos >= Data'First
       and then Pos <= SE_Offset'Last - SE_Offset (Len)
       and then Pos + SE_Offset (Len) - 1 <= Data'Last,
     Post =>
       Read_Variable_Int'Result <= Max_For_Bytes (Var_Len_Bytes (Len))
   is
      Result : Unsigned_64 := 0;
   begin
      for I in 0 .. Len - 1 loop
         Result := Shift_Left (Result, 8)
                   or Unsigned_64 (Data (Pos + SE_Offset (I)));
         pragma Loop_Invariant (Pos + SE_Offset (I) <= Data'Last);
         pragma Loop_Invariant
           (Result <= Max_For_Bytes (Var_Len_Bytes (I + 1)));
      end loop;
      return Result;
   end Read_Variable_Int;

   --  Write N bytes (1..8) big-endian into Result starting at Pos.
   procedure Write_Variable_Int
     (Result : in out Byte_Array;
      Pos    : SE_Offset;
      Len    : Positive;
      Value  : Unsigned_64)
     with Pre =>
       Result'First >= 0
       and then Result'Last < SE_Offset'Last
       and then Len in 1 .. 8
       and then Pos >= Result'First
       and then Pos <= SE_Offset'Last - SE_Offset (Len)
       and then Pos + SE_Offset (Len) - 1 <= Result'Last
   is
      V : Unsigned_64 := Value;
   begin
      for I in reverse 0 .. Len - 1 loop
         Result (Pos + SE_Offset (I)) := Byte (V and 16#FF#);
         V := Shift_Right (V, 8);
         pragma Loop_Invariant (Pos + SE_Offset (I) <= Result'Last);
      end loop;
   end Write_Variable_Int;

   -----------------------
   -- Decode_PDU_Header --
   -----------------------

   function Decode_PDU_Header (Data : Byte_Array) return CFDP_Decode_Result is
      B0 : constant U8 := U8 (Data (Data'First));
      B1 : constant U8 := U8 (Data (Data'First + 1));
      B2 : constant U8 := U8 (Data (Data'First + 2));
      B3 : constant U8 := U8 (Data (Data'First + 3));

      --  Byte 0 fields
      Ver   : constant CFDP_Version :=
        CFDP_Version (Shift_Right (B0, 5) and 16#07#);
      P_T   : constant PDU_Type :=
        (if (Shift_Right (B0, 4) and 1) = 0
         then File_Directive else File_Data);
      Dir_V : constant Direction :=
        (if (Shift_Right (B0, 3) and 1) = 0
         then Toward_Receiver else Toward_Sender);
      TM    : constant Transmission_Mode :=
        (if (Shift_Right (B0, 2) and 1) = 0
         then Acknowledged else Unacknowledged);
      CRC_V : constant CRC_Flag :=
        (if (Shift_Right (B0, 1) and 1) = 0
         then CRC_Not_Present else CRC_Present);
      LF    : constant Large_File_Flag :=
        (if (B0 and 1) = 0 then Small_File else Large_File);

      --  Bytes 1-2: Data Field Length
      DFL : constant U16 := Shift_Left (U16 (B1), 8) or U16 (B2);

      --  Byte 3 fields
      SC    : constant Segmentation_Control :=
        (if (Shift_Right (B3, 7) and 1) = 0
         then Boundaries_Preserved else Boundaries_Not_Preserved);
      E_Len : constant Entity_ID_Length :=
        Entity_ID_Length ((Shift_Right (B3, 4) and 16#07#) + 1);
      SM    : constant Segment_Metadata_Flag :=
        (if (Shift_Right (B3, 3) and 1) = 0 then Not_Present else Present);
      T_Len : constant Transaction_Seq_Length :=
        Transaction_Seq_Length ((B3 and 16#07#) + 1);

      --  Total header = 4 + E_Len + T_Len + E_Len
      Var_Len : constant SE_Offset :=
        2 * SE_Offset (E_Len) + SE_Offset (T_Len);
      Total   : constant SE_Offset :=
        SE_Offset (CFDP_Fixed_Header_Size) + Var_Len;
   begin
      if Ver /= Current_CFDP_Version then
         return (Status     => Err_Invalid_Version,
                 Header     => (others => <>),
                 Header_Len => 0);
      end if;

      if Data'Length < Total then
         return (Status     => Err_Truncated,
                 Header     => (others => <>),
                 Header_Len => 0);
      end if;

      declare
         Pos : SE_Offset := Data'First + CFDP_Fixed_Header_Size;

         Src : constant Entity_ID :=
           Read_Variable_Int (Data, Pos, Positive (E_Len));

         TSN_Pos : constant SE_Offset := Pos + SE_Offset (E_Len);
         TSN : constant Transaction_Seq_Num :=
           Read_Variable_Int (Data, TSN_Pos, Positive (T_Len));

         Dst_Pos : constant SE_Offset := TSN_Pos + SE_Offset (T_Len);
         Dst : constant Entity_ID :=
           Read_Variable_Int (Data, Dst_Pos, Positive (E_Len));
      begin
         pragma Unreferenced (Pos);
         return (Status     => OK,
                 Header     =>
                   (Version         => Ver,
                    PDU_Kind        => P_T,
                    Dir             => Dir_V,
                    Trans_Mode      => TM,
                    CRC             => CRC_V,
                    Large_File      => LF,
                    Data_Field_Len  => DFL,
                    Seg_Control     => SC,
                    Entity_Len      => E_Len,
                    Seg_Meta        => SM,
                    Trans_Seq_Len   => T_Len,
                    Source_Entity   => Src,
                    Transaction_Seq => TSN,
                    Dest_Entity     => Dst),
                 Header_Len => Total);
      end;
   end Decode_PDU_Header;

   -----------------------
   -- Encode_PDU_Header --
   -----------------------

   function Encode_PDU_Header (H : CFDP_PDU_Header) return Byte_Array is
      Var_Len : constant SE_Offset :=
        2 * SE_Offset (H.Entity_Len) + SE_Offset (H.Trans_Seq_Len);
      Total   : constant SE_Offset :=
        SE_Offset (CFDP_Fixed_Header_Size) + Var_Len;
      Result  : Byte_Array (0 .. Total - 1) := [others => 0];

      --  Byte 0
      V_Bits : constant U8 := U8 (H.Version);
      P_Bit  : constant U8 :=
        (if H.PDU_Kind = File_Directive then 0 else 1);
      D_Bit  : constant U8 :=
        (if H.Dir = Toward_Receiver then 0 else 1);
      T_Bit  : constant U8 :=
        (if H.Trans_Mode = Acknowledged then 0 else 1);
      C_Bit  : constant U8 :=
        (if H.CRC = CRC_Not_Present then 0 else 1);
      L_Bit  : constant U8 :=
        (if H.Large_File = Small_File then 0 else 1);

      --  Byte 3
      SC_Bit : constant U8 :=
        (if H.Seg_Control = Boundaries_Preserved then 0 else 1);
      EL_Bits : constant U8 := U8 (H.Entity_Len) - 1;
      SM_Bit  : constant U8 :=
        (if H.Seg_Meta = Not_Present then 0 else 1);
      TL_Bits : constant U8 := U8 (H.Trans_Seq_Len) - 1;
   begin
      Result (0) := Byte (Shift_Left (V_Bits, 5)
                          or Shift_Left (P_Bit, 4)
                          or Shift_Left (D_Bit, 3)
                          or Shift_Left (T_Bit, 2)
                          or Shift_Left (C_Bit, 1)
                          or L_Bit);
      Result (1) := Byte (Shift_Right (H.Data_Field_Len, 8));
      Result (2) := Byte (H.Data_Field_Len and 16#FF#);
      Result (3) := Byte (Shift_Left (SC_Bit, 7)
                          or Shift_Left (EL_Bits, 4)
                          or Shift_Left (SM_Bit, 3)
                          or TL_Bits);

      --  Variable-length fields
      declare
         Pos : SE_Offset := CFDP_Fixed_Header_Size;
      begin
         Write_Variable_Int
           (Result, Pos, Positive (H.Entity_Len), H.Source_Entity);
         Pos := Pos + SE_Offset (H.Entity_Len);

         Write_Variable_Int
           (Result, Pos, Positive (H.Trans_Seq_Len), H.Transaction_Seq);
         Pos := Pos + SE_Offset (H.Trans_Seq_Len);

         Write_Variable_Int
           (Result, Pos, Positive (H.Entity_Len), H.Dest_Entity);
      end;

      return Result;
   end Encode_PDU_Header;

   -----------------
   -- Is_CFDP_PDU --
   -----------------

   function Is_CFDP_PDU (Data : Byte_Array) return Boolean is
      B0 : constant U8 := U8 (Data (Data'First));
   begin
      return (Shift_Right (B0, 5) and 16#07#) = U8 (Current_CFDP_Version);
   end Is_CFDP_PDU;

   ----------------------
   -- Compute_PDU_CRC --
   ----------------------

   function Compute_PDU_CRC (PDU_Body : Byte_Array)
     return Interfaces.Unsigned_16
   is
   begin
      return Interfaces.Unsigned_16 (CCSDS.CRC16.Compute (PDU_Body));
   end Compute_PDU_CRC;

   --------------------
   -- Verify_PDU_CRC --
   --------------------

   function Verify_PDU_CRC (Full : Byte_Array) return Boolean is
     (CCSDS.CRC16.Verify_Trailer (Full));

end CCSDS.CFDP;
