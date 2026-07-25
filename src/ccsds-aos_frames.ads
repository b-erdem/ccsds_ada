--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS Advanced Orbiting Systems (AOS) Transfer Frame (CCSDS 732.0-B-4).
--
--  AOS provides an alternative to Space Packets for high-rate missions.
--  The AOS Transfer Frame is a fixed-length frame used on the space link.
--
--  Frame Primary Header (6 bytes = 48 bits):
--    [0:1]   Transfer Frame Version Number (= 01)       -- 2 bits
--    [2:9]   Spacecraft ID (SCID)                       -- 8 bits
--    [10:15] Virtual Channel ID (VCID)                  -- 6 bits
--    [16:39] Virtual Channel Frame Count                -- 24 bits
--    [40:47] Signaling Field                            -- 8 bits
--              Bit 40: Replay Flag
--              Bit 41: VC Frame Count Usage Flag
--              Bit 42-43: Reserved Spare (00)
--              Bit 44-47: VC Frame Count Cycle (4 bits)
--
--  Optional: Frame Header Error Control (2 bytes)
--  Optional: Insert Zone (mission-defined)
--  Data Field
--  Optional: Operational Control Field (4 bytes)
--  Optional: Frame Error Control Field (2 bytes CRC)

package CCSDS.AOS_Frames is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;

   --  AOS Transfer Frame Version Number (always 01 binary = 1)
   type Frame_Version_Number is range 0 .. 3
     with Size => 2;

   AOS_Version : constant Frame_Version_Number := 1;

   --  Spacecraft Identifier (8 bits)
   type Spacecraft_ID is range 0 .. 255
     with Size => 8;

   --  Virtual Channel Identifier (6 bits)
   type Virtual_Channel_ID is range 0 .. 63
     with Size => 6;

   --  Virtual Channel Frame Count (24 bits)
   type Frame_Count_Type is range 0 .. 16#FFFFFF#;

   --  Signaling field components
   type Replay_Flag is (Not_Replay, Replay)
     with Size => 1;

   type VC_Count_Usage is (Nominal, Redundant)
     with Size => 1;

   type VC_Count_Cycle is range 0 .. 15
     with Size => 4;

   --  Signaling Field record
   type Signaling_Field is record
      Replay       : Replay_Flag    := Not_Replay;
      Count_Usage  : VC_Count_Usage := Nominal;
      Count_Cycle  : VC_Count_Cycle := 0;
   end record;

   --  AOS Transfer Frame Primary Header
   type AOS_Frame_Header is record
      Version      : Frame_Version_Number := AOS_Version;
      SCID         : Spacecraft_ID        := 0;
      VCID         : Virtual_Channel_ID   := 0;
      Frame_Count  : Frame_Count_Type     := 0;
      Signaling    : Signaling_Field;
   end record;

   --  Primary header is always 6 bytes
   AOS_Header_Size : constant := 6;

   subtype AOS_Header_Bytes is Byte_Array (0 .. 5);

   --  Decode status
   type AOS_Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Version,
      Err_Reserved_Spare);

   type AOS_Header_Decode_Result is record
      Status : AOS_Decode_Status := OK;
      Header : AOS_Frame_Header;
   end record;

   --  Encode an AOS frame header into 6 bytes.
   function Encode_Header (H : AOS_Frame_Header) return AOS_Header_Bytes
     with Pre => H.Version = AOS_Version;

   --  Decode an AOS frame header from a byte buffer.
   function Decode_Header (Data : Byte_Array) return AOS_Header_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= AOS_Header_Size,
     Post =>
       (if Decode_Header'Result.Status = OK then
          Decode_Header'Result.Header.Version = AOS_Version);

   --  Check if buffer starts with a valid AOS frame header.
   function Is_Valid_Frame (Data : Byte_Array) return Boolean
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last;

   --  Extract Spacecraft ID from raw frame bytes.
   function Extract_SCID (Data : Byte_Array) return Spacecraft_ID
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= AOS_Header_Size;

   --  Extract Virtual Channel ID from raw frame bytes.
   function Extract_VCID (Data : Byte_Array) return Virtual_Channel_ID
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= AOS_Header_Size;

   -------------------------------------------------------------------
   --  Frame Error Control Field (FECF) support                     --
   --  CCSDS 732.0-B-4 Section 4.1.4.4                              --
   -------------------------------------------------------------------
   --
   --  When a managed-parameter FECF is present on an AOS frame, the
   --  final two octets are a CRC-16-CCITT-FALSE over every preceding
   --  byte in the frame (primary header + insert zone + data field +
   --  operational control field, as applicable).

   FECF_Size : constant := 2;

   --  Compute the FECF over an AOS frame body that does NOT yet
   --  include the trailer. The caller appends Write_BE of the result
   --  as the frame's last two bytes.
   function Compute_FECF (Frame_Body : Byte_Array)
     return Interfaces.Unsigned_16
     with Pre => Frame_Body'First >= 0
                 and then Frame_Body'Last < SE_Offset'Last;

   --  Verify the FECF on a full AOS frame (body + 2-byte trailer).
   --  Returns True iff the trailing two bytes match the CRC-16 of
   --  everything before them. Requires Full'Length >= FECF_Size.
   function Verify_FECF (Full : Byte_Array) return Boolean
     with Pre => Full'First >= 0
                 and then Full'Last < SE_Offset'Last
                 and then Full'Length >= AOS_Header_Size + FECF_Size;

end CCSDS.AOS_Frames;
