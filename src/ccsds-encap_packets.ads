--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS Encapsulation Packet (CCSDS 133.1-B-3).
--
--  Encapsulation Packets allow non-CCSDS protocols (e.g., IP) to be
--  carried over CCSDS space links. They share the version field position
--  with Space Packets but use a distinct 4-byte header with Version = 7.
--
--  Header layout (6 bytes):
--    [0:2]   Packet Version Number (= 111 = 7)            -- 3 bits
--    [3:6]   Encapsulation Protocol ID                     -- 4 bits
--    [7:9]   Length of Length field                         -- 3 bits
--            000 = variable (idle packet)
--            001 = 1 byte, 010 = 2 bytes, 100 = 4 bytes
--    [10:13] User Defined Field                            -- 4 bits
--    [14:15] Protocol ID Extension                         -- 2 bits
--    [16:31] CCSDS Defined Field                           -- 16 bits
--            Interpretation depends on Encap Protocol ID
--
--  Note: The "Length of Length" determines how many additional bytes
--  after the fixed 4-byte header encode the packet data length.

package CCSDS.Encap_Packets is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;

   --  Encapsulation Packet Version (always 7)
   Encap_Version : constant Packet_Version_Number := 7;

   --  Encapsulation Protocol Identifier (4 bits)
   type Encap_Protocol_ID is range 0 .. 15
     with Size => 4;

   --  Well-known protocol IDs
   Encap_Idle    : constant Encap_Protocol_ID := 0;   --  Idle packet
   Encap_IPv4    : constant Encap_Protocol_ID := 1;   --  Internet Protocol v4
   Encap_IPv6    : constant Encap_Protocol_ID := 2;   --  Internet Protocol v6
   Encap_MPLS    : constant Encap_Protocol_ID := 3;   --  MPLS
   Encap_ETH     : constant Encap_Protocol_ID := 4;   --  Ethernet
   Encap_DVB_S2  : constant Encap_Protocol_ID := 5;   --  DVB-S2 GSE
   Encap_Private : constant Encap_Protocol_ID := 15;  --  Private/experimental

   --  Length of Length encoding (3 bits)
   type Length_Of_Length is (LOL_Variable, LOL_1, LOL_2, LOL_4)
     with Size => 3;

   --  Protocol ID Extension (2 bits)
   type Protocol_ID_Extension is range 0 .. 3
     with Size => 2;

   --  User Defined Field (4 bits)
   subtype User_Defined_Field is U8 range 0 .. 15;

   --  Encapsulation Packet Header
   type Encap_Packet_Header is record
      Protocol     : Encap_Protocol_ID      := Encap_Idle;
      Len_Of_Len   : Length_Of_Length        := LOL_Variable;
      User_Defined : User_Defined_Field     := 0;
      Proto_Ext    : Protocol_ID_Extension  := 0;
      CCSDS_Field  : U16                    := 0;
   end record;

   --  Fixed header size is 4 bytes
   Encap_Header_Size : constant := 4;

   subtype Encap_Header_Bytes is Byte_Array (0 .. 3);

   --  Decode status
   type Encap_Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Version,
      Err_Reserved_LOL);

   type Encap_Decode_Result is record
      Status : Encap_Decode_Status := OK;
      Header : Encap_Packet_Header;
   end record;

   --  Encode an Encapsulation Packet header into 4 bytes.
   function Encode_Header (H : Encap_Packet_Header) return Encap_Header_Bytes;

   --  Check if buffer starts with a valid Encapsulation Packet
   --  (version = 7).
   function Is_Encap_Packet (Data : Byte_Array) return Boolean is
     ((Interfaces.Shift_Right (U8 (Data (Data'First)), 5) and 16#07#)
        = U8 (Encap_Version))
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= 1;

   --  Decode an Encapsulation Packet header from a byte buffer.
   --  On OK, the buffer is guaranteed to be a valid Encapsulation Packet
   --  (version = 7) with a non-reserved Length-of-Length value.
   function Decode_Header (Data : Byte_Array) return Encap_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Encap_Header_Size,
     Post =>
       (if Decode_Header'Result.Status = OK then
          Is_Encap_Packet (Data));

   pragma Inline (Is_Encap_Packet);

end CCSDS.Encap_Packets;
