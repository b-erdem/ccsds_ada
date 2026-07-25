--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

with System.Storage_Elements;
with Interfaces;

--  CCSDS (Consultative Committee for Space Data Systems) core types.
--
--  Root package providing shared types and subtypes for the CCSDS
--  protocol suite: Space Packets (133.0-B-1), Time Codes (301.0-B-4),
--  AOS Transfer Frames (732.0-B-4), Encapsulation Packets (133.1-B-3),
--  CFDP PDU (727.0-B-5), and SLE identifiers (132.0-B-3).
--  All child package encoders/decoders are SPARK-proved at Level 2.
--
--  Design:
--    - pragma Pure: no global state, safe for concurrent use
--    - No heap allocation: all stack-bounded
--    - System.Storage_Elements for binary data (available in Light/ZFP
--      runtime profiles used in flight software; no Ada.Streams
--      dependency)

package CCSDS is

   pragma Pure;
   pragma SPARK_Mode;

   package SSE renames System.Storage_Elements;
   subtype Byte is SSE.Storage_Element;
   subtype Byte_Array is SSE.Storage_Array;
   subtype SE_Offset is SSE.Storage_Offset;

   use type Interfaces.Unsigned_8;

   subtype U8 is Interfaces.Unsigned_8;
   subtype U16 is Interfaces.Unsigned_16;

   --  CCSDS 133.0-B-1 Section 4.1.2: Packet Version Number
   --  Currently only version 0 is defined.
   type Packet_Version_Number is range 0 .. 7
     with Size => 3;

   Current_Version : constant Packet_Version_Number := 0;

   --  CCSDS 133.0-B-1 Section 4.1.2.3: Packet Type
   type Packet_Type_Id is (Telemetry, Telecommand)
     with Size => 1;

   --  CCSDS 133.0-B-1 Section 4.1.2.4: Secondary Header Flag
   type Secondary_Header_Flag is (Absent, Present)
     with Size => 1;

   --  CCSDS 133.0-B-1 Section 4.1.2.5: Application Process Identifier
   --  0x000-0x7FE = valid application APIDs, 0x7FF = idle packet
   type APID_Type is range 0 .. 16#7FF#
     with Size => 11;

   APID_Idle : constant APID_Type := 16#7FF#;

   --  CCSDS 133.0-B-1 Section 4.1.2.6: Sequence Flags
   type Sequence_Flag is
     (Continuation, First_Segment, Last_Segment, Standalone)
     with Size => 2;

   --  CCSDS 133.0-B-1 Section 4.1.2.7: Packet Sequence Count
   type Sequence_Count_Type is range 0 .. 16#3FFF#
     with Size => 14;

   --  CCSDS 133.0-B-1 Section 4.1.3.1: Packet Data Length
   --  Value is (number of octets in data field) - 1
   type Data_Length_Type is range 0 .. 16#FFFF#
     with Size => 16;

   --  Primary Header size is always 6 bytes (48 bits)
   Header_Size : constant := 6;

   --  Maximum data field size: 65536 bytes (Data_Length = 16#FFFF# => 65536)
   Max_Data_Size : constant := 65536;

   --  Maximum total packet size: header + max data
   Max_Packet_Size : constant := Header_Size + Max_Data_Size;

   --  Space Packet Primary Header (CCSDS 133.0-B-1 Section 4.1.2)
   type Space_Packet_Header is record
      Version        : Packet_Version_Number := Current_Version;
      Packet_Type    : Packet_Type_Id        := Telemetry;
      Sec_Header     : Secondary_Header_Flag := Absent;
      App_Id         : APID_Type             := 0;
      Seq_Flags      : Sequence_Flag         := Standalone;
      Seq_Count      : Sequence_Count_Type   := 0;
      Data_Length     : Data_Length_Type      := 0;
   end record;

   --  Decode status for error reporting without exceptions
   type Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Version,
      Err_Data_Truncated);

   --  Result of header decode operation
   type Header_Decode_Result is record
      Status : Decode_Status := OK;
      Header : Space_Packet_Header;
   end record;

   --  Fixed-size array for encoded header (always 6 bytes)
   subtype Header_Bytes is Byte_Array (0 .. 5);

   --  Result of full packet decode operation
   type Packet_Decode_Result is record
      Status      : Decode_Status := OK;
      Header      : Space_Packet_Header;
      Data_First  : SE_Offset := 0;
      Data_Last   : SE_Offset := 0;
   end record;

   --  Conversion helpers for Packet_Type_Id
   function Packet_Type_To_Bit (PT : Packet_Type_Id) return U8 is
     (case PT is
         when Telemetry   => 0,
         when Telecommand => 1);

   function Bit_To_Packet_Type (B : U8) return Packet_Type_Id is
     (if B = 0 then Telemetry else Telecommand)
     with Pre => B <= 1;

   --  Conversion helpers for Secondary_Header_Flag
   function Sec_Header_To_Bit (SH : Secondary_Header_Flag) return U8 is
     (case SH is
         when Absent  => 0,
         when Present => 1);

   function Bit_To_Sec_Header (B : U8) return Secondary_Header_Flag is
     (if B = 0 then Absent else Present)
     with Pre => B <= 1;

   --  Conversion helpers for Sequence_Flag
   function Seq_Flag_To_Bits (SF : Sequence_Flag) return U8 is
     (case SF is
         when Continuation  => 0,
         when First_Segment => 1,
         when Last_Segment  => 2,
         when Standalone    => 3);

   subtype Seq_Flag_Encoding is U8 range 0 .. 3;

   function Bits_To_Seq_Flag (B : Seq_Flag_Encoding) return Sequence_Flag is
     (case B is
         when 0 => Continuation,
         when 1 => First_Segment,
         when 2 => Last_Segment,
         when 3 => Standalone);

   pragma Inline (Packet_Type_To_Bit, Bit_To_Packet_Type);
   pragma Inline (Sec_Header_To_Bit, Bit_To_Sec_Header);
   pragma Inline (Seq_Flag_To_Bits, Bits_To_Seq_Flag);

end CCSDS;
