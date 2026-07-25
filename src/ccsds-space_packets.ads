--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS Space Packet Protocol encoder/decoder (CCSDS 133.0-B-1).
--
--  Provides functions to encode and decode Space Packet Primary Headers
--  and full packets. All functions are SPARK-proved at Level 2 with
--  pre/postconditions ensuring memory safety and correctness.
--
--  Binary layout of the 6-byte Primary Header:
--
--    Byte 0:  [VVV T S AAA]
--      VVV = Packet Version Number (3 bits)
--      T   = Packet Type (1 bit)
--      S   = Secondary Header Flag (1 bit)
--      AAA = APID high 3 bits
--
--    Byte 1:  [AAAAAAAA]
--      APID low 8 bits
--
--    Byte 2:  [FF CCCCCC]
--      FF     = Sequence Flags (2 bits)
--      CCCCCC = Sequence Count high 6 bits
--
--    Byte 3:  [CCCCCCCC]
--      Sequence Count low 8 bits
--
--    Byte 4:  [LLLLLLLL]
--      Data Length high 8 bits
--
--    Byte 5:  [LLLLLLLL]
--      Data Length low 8 bits

package CCSDS.Space_Packets is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;

   --  Encode a Space Packet Header into 6 bytes.
   function Encode_Header (H : Space_Packet_Header) return Header_Bytes
     with Pre => H.Version = Current_Version;

   --  Decode a Space Packet Header from a byte buffer.
   function Decode_Header (Data : Byte_Array) return Header_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Header_Size,
     Post =>
       (if Decode_Header'Result.Status = OK then
          Decode_Header'Result.Header.Version = Current_Version);

   --  Validate that a byte buffer contains a well-formed Space Packet.
   --  Checks: minimum length, version number, data length vs buffer.
   function Is_Valid_Packet (Data : Byte_Array) return Boolean
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last;

   --  Extract the APID from raw packet bytes without full decode.
   function Extract_APID (Data : Byte_Array) return APID_Type
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Header_Size;

   --  Extract the Sequence Count from raw packet bytes.
   function Extract_Seq_Count (Data : Byte_Array) return Sequence_Count_Type
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Header_Size;

   --  Extract the Packet Type from raw packet bytes.
   function Extract_Packet_Type (Data : Byte_Array) return Packet_Type_Id
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Header_Size;

   --  Extract the Sequence Flags from raw packet bytes.
   function Extract_Seq_Flags (Data : Byte_Array) return Sequence_Flag
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= Header_Size;

   --  Encode a full packet: header + data payload.
   --  The Data_Length field in H must equal Payload'Length - 1.
   function Encode_Packet
     (H       : Space_Packet_Header;
      Payload : Byte_Array) return Byte_Array
     with Pre =>
       H.Version = Current_Version
       and then Payload'First >= 0
       and then Payload'Last < SE_Offset'Last - SE_Offset (Header_Size)
       and then Payload'Length >= 1
       and then Payload'Length <= Max_Data_Size
       and then SE_Offset (H.Data_Length) = Payload'Length - 1,
     Post =>
       Encode_Packet'Result'Length =
         SE_Offset (Header_Size) + Payload'Length;

   --  Decode a full packet from a byte buffer.
   --  On success, Data_First/Data_Last give the data field range
   --  within the original buffer.
   function Decode_Packet (Data : Byte_Array) return Packet_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Last < SE_Offset'Last - SE_Offset (Header_Size),
     Post =>
       (if Decode_Packet'Result.Status = OK then
          Decode_Packet'Result.Header.Version = Current_Version
          and then Decode_Packet'Result.Data_First >= Data'First
          and then Decode_Packet'Result.Data_Last <= Data'Last
          and then Decode_Packet'Result.Data_First <=
            Decode_Packet'Result.Data_Last);

   --  Compute expected total packet length from header Data_Length field.
   --  Total = Header_Size + Data_Length + 1
   function Expected_Packet_Length
     (DL : Data_Length_Type) return SE_Offset
   is (SE_Offset (DL) + SE_Offset (Header_Size) + 1);

   pragma Inline (Expected_Packet_Length);

end CCSDS.Space_Packets;
