--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS File Delivery Protocol (CFDP) PDU parsing (CCSDS 727.0-B-5).
--
--  CFDP provides reliable file delivery over space links. This package
--  implements parsing of CFDP PDU (Protocol Data Unit) fixed headers.
--
--  PDU Header (4 bytes fixed + variable entity/transaction IDs):
--    Byte 0:
--      [0:2]  Version (3 bits, = 001)
--      [3]    PDU Type (0 = File Directive, 1 = File Data)
--      [4]    Direction (0 = toward receiver, 1 = toward sender)
--      [5]    Transmission Mode (0 = acknowledged, 1 = unacknowledged)
--      [6]    CRC Flag (0 = CRC not present, 1 = CRC present)
--      [7]    Large File Flag (0 = small/32-bit, 1 = large/64-bit)
--    Bytes 1-2:
--      [0:15] PDU Data Field Length (16 bits)
--    Byte 3:
--      [0]    Segmentation Control (0 = boundaries preserved)
--      [1:3]  Length of Entity IDs - 1 (3 bits, 0..7 => 1..8 bytes)
--      [4]    Segment Metadata Flag (0 = not present)
--      [5:7]  Length of Transaction Seq Num - 1 (3 bits, 0..7 => 1..8)
--    Variable:
--      Source Entity ID (1..8 bytes)
--      Transaction Sequence Number (1..8 bytes)
--      Destination Entity ID (1..8 bytes)

package CCSDS.CFDP is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;
   use type Interfaces.Unsigned_64;

   --  CFDP Version (always 001 = 1 for CFDP v4/727.0-B-5)
   type CFDP_Version is range 0 .. 7
     with Size => 3;

   Current_CFDP_Version : constant CFDP_Version := 1;

   --  PDU Type
   type PDU_Type is (File_Directive, File_Data)
     with Size => 1;

   --  Direction
   type Direction is (Toward_Receiver, Toward_Sender)
     with Size => 1;

   --  Transmission Mode
   type Transmission_Mode is (Acknowledged, Unacknowledged)
     with Size => 1;

   --  CRC presence
   type CRC_Flag is (CRC_Not_Present, CRC_Present)
     with Size => 1;

   --  Large file flag (32-bit vs 64-bit file sizes/offsets)
   type Large_File_Flag is (Small_File, Large_File)
     with Size => 1;

   --  Segmentation control
   type Segmentation_Control is (Boundaries_Preserved, Boundaries_Not_Preserved)
     with Size => 1;

   --  Segment metadata flag
   type Segment_Metadata_Flag is (Not_Present, Present)
     with Size => 1;

   --  Length of entity IDs (1..8 bytes)
   type Entity_ID_Length is range 1 .. 8;

   --  Length of transaction sequence number (1..8 bytes)
   type Transaction_Seq_Length is range 1 .. 8;

   --  Entity ID (up to 64 bits)
   subtype Entity_ID is Interfaces.Unsigned_64;

   --  Transaction Sequence Number (up to 64 bits)
   subtype Transaction_Seq_Num is Interfaces.Unsigned_64;

   --  CFDP PDU Fixed Header (first 4 bytes)
   type CFDP_PDU_Header is record
      Version          : CFDP_Version          := Current_CFDP_Version;
      PDU_Kind         : PDU_Type              := File_Directive;
      Dir              : Direction             := Toward_Receiver;
      Trans_Mode       : Transmission_Mode     := Acknowledged;
      CRC              : CRC_Flag              := CRC_Not_Present;
      Large_File       : Large_File_Flag       := Small_File;
      Data_Field_Len   : U16                   := 0;
      Seg_Control      : Segmentation_Control  := Boundaries_Preserved;
      Entity_Len       : Entity_ID_Length      := 1;
      Seg_Meta         : Segment_Metadata_Flag := Not_Present;
      Trans_Seq_Len    : Transaction_Seq_Length := 1;
      Source_Entity    : Entity_ID             := 0;
      Transaction_Seq  : Transaction_Seq_Num   := 0;
      Dest_Entity      : Entity_ID             := 0;
   end record;

   --  Fixed portion is 4 bytes, variable portion depends on entity/seq lengths
   CFDP_Fixed_Header_Size : constant := 4;

   --  Maximum header size: 4 + 8 + 8 + 8 = 28 bytes
   CFDP_Max_Header_Size : constant := 28;

   --  Minimum header size: 4 + 1 + 1 + 1 = 7 bytes
   CFDP_Min_Header_Size : constant := 7;

   --  Decode status
   type CFDP_Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Version);

   type CFDP_Decode_Result is record
      Status      : CFDP_Decode_Status := OK;
      Header      : CFDP_PDU_Header;
      Header_Len  : SE_Offset := 0;  --  total header bytes consumed
   end record;

   --  Byte count for variable-length fields (1..8).
   subtype Var_Len_Bytes is Positive range 1 .. 8;

   --  Maximum value that fits in Len bytes (1..8).
   function Max_For_Bytes (Len : Var_Len_Bytes)
     return Interfaces.Unsigned_64 is
     (case Len is
         when 1 => 16#FF#,
         when 2 => 16#FFFF#,
         when 3 => 16#FF_FFFF#,
         when 4 => 16#FFFF_FFFF#,
         when 5 => 16#FF_FFFF_FFFF#,
         when 6 => 16#FFFF_FFFF_FFFF#,
         when 7 => 16#FF_FFFF_FFFF_FFFF#,
         when 8 => Interfaces.Unsigned_64'Last);

   --  Decode a CFDP PDU header from a byte buffer.
   function Decode_PDU_Header (Data : Byte_Array) return CFDP_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= CFDP_Min_Header_Size,
     Post =>
       (if Decode_PDU_Header'Result.Status = OK then
          Decode_PDU_Header'Result.Header.Version = Current_CFDP_Version
          and then Decode_PDU_Header'Result.Header_Len >=
            SE_Offset (CFDP_Min_Header_Size)
          and then Decode_PDU_Header'Result.Header_Len <=
            Data'Length
          and then Decode_PDU_Header'Result.Header.Source_Entity <=
            Max_For_Bytes (Var_Len_Bytes
              (Decode_PDU_Header'Result.Header.Entity_Len))
          and then Decode_PDU_Header'Result.Header.Dest_Entity <=
            Max_For_Bytes (Var_Len_Bytes
              (Decode_PDU_Header'Result.Header.Entity_Len))
          and then Decode_PDU_Header'Result.Header.Transaction_Seq <=
            Max_For_Bytes (Var_Len_Bytes
              (Decode_PDU_Header'Result.Header.Trans_Seq_Len)));

   --  Encode a CFDP PDU header.
   function Encode_PDU_Header (H : CFDP_PDU_Header) return Byte_Array
     with Pre =>
       H.Version = Current_CFDP_Version
       and then H.Source_Entity <= Max_For_Bytes (Var_Len_Bytes (H.Entity_Len))
       and then H.Dest_Entity <= Max_For_Bytes (Var_Len_Bytes (H.Entity_Len))
       and then H.Transaction_Seq <=
         Max_For_Bytes (Var_Len_Bytes (H.Trans_Seq_Len)),
     Post =>
       Encode_PDU_Header'Result'Length >= CFDP_Min_Header_Size
       and Encode_PDU_Header'Result'Length <= CFDP_Max_Header_Size;

   --  Check if buffer starts with a valid CFDP PDU (version = 001).
   function Is_CFDP_PDU (Data : Byte_Array) return Boolean
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= 1;

   --  File Directive codes (CCSDS 727.0-B-5 Table 5-4)
   type Directive_Code is
     (DC_EOF,          --  04: End of File
      DC_Finished,     --  05: Finished
      DC_ACK,          --  06: Acknowledgement
      DC_Metadata,     --  07: Metadata
      DC_NAK,          --  08: Negative Acknowledgement
      DC_Prompt,       --  09: Prompt
      DC_Keep_Alive);  --  12: Keep Alive

   function Directive_To_Code (D : Directive_Code) return U8 is
     (case D is
         when DC_EOF        => 16#04#,
         when DC_Finished   => 16#05#,
         when DC_ACK        => 16#06#,
         when DC_Metadata   => 16#07#,
         when DC_NAK        => 16#08#,
         when DC_Prompt     => 16#09#,
         when DC_Keep_Alive => 16#0C#);

   --  Condition codes (CCSDS 727.0-B-5 Table 5-5)
   type Condition_Code is
     (CC_No_Error,
      CC_Positive_ACK_Limit,
      CC_Keep_Alive_Limit,
      CC_Invalid_Transmission_Mode,
      CC_Filestore_Rejection,
      CC_File_Checksum_Failure,
      CC_File_Size_Error,
      CC_NAK_Limit,
      CC_Inactivity,
      CC_Invalid_File_Structure,
      CC_Check_Limit,
      CC_Unsupported_Checksum,
      CC_Suspend_Received,
      CC_Cancel_Received);

   pragma Inline (Max_For_Bytes, Directive_To_Code);

   -------------------------------------------------------------------
   --  CFDP PDU CRC support                                         --
   --  CCSDS 727.0-B-5 Section 5.2.2                                --
   -------------------------------------------------------------------
   --
   --  When the CRC flag on a PDU is CRC_Present, a two-byte
   --  CRC-16-CCITT-FALSE trailer is appended to the PDU, computed
   --  over every preceding byte of the PDU (header + data field).

   PDU_CRC_Size : constant := 2;

   --  Compute the 2-byte PDU CRC over a serialised PDU that does NOT
   --  yet include its trailer. Caller appends the two trailer bytes
   --  in big-endian order.
   function Compute_PDU_CRC (PDU_Body : Byte_Array)
     return Interfaces.Unsigned_16
     with Pre => PDU_Body'First >= 0
                 and then PDU_Body'Last < SE_Offset'Last;

   --  Verify the CRC trailer on a complete PDU (header + data + CRC).
   function Verify_PDU_CRC (Full : Byte_Array) return Boolean
     with Pre => Full'First >= 0
                 and then Full'Last < SE_Offset'Last
                 and then Full'Length >=
                   SE_Offset (CFDP_Min_Header_Size) + SE_Offset (PDU_CRC_Size);

end CCSDS.CFDP;
