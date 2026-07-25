--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS Time Code Formats (CCSDS 301.0-B-4).
--
--  Implements parsing for the two most common CCSDS time code formats:
--
--  CUC (CCSDS Unsegmented Code):
--    A free-running counter split into coarse and fine sections.
--    P-field (1-2 bytes, optional if agreed) identifies the format:
--      [P=1] [Time Code ID = 001 or 010] [Coarse octets - 1 (2 bits)]
--      [Fine octets (2 bits)]
--    T-field: coarse time (1-4 bytes) + fine time (0-3 bytes)
--    Agency-defined epoch (commonly 1958-01-01 for TAI).
--
--  CDS (CCSDS Day Segmented):
--    Day count + milliseconds within day + optional microseconds.
--    P-field (1-2 bytes, optional if agreed) identifies the format:
--      [P=0] [Time Code ID = 100] [Epoch = 0 or 1]
--      [Day segment length (1 bit): 0 = 16-bit, 1 = 24-bit]
--      [Sub-millisecond resolution (2 bits)]
--    T-field: Day (2 or 3 bytes) + ms of day (4 bytes)
--      + optional sub-ms (2 bytes)
--    Epoch 0 = 1958-01-01 (TAI), Epoch 1 = agency-defined.

package CCSDS.Time_Codes is

   pragma Pure;
   pragma SPARK_Mode;

   use type SE_Offset;
   use type Interfaces.Unsigned_32;

   ---------------------
   --  CUC Time Code  --
   ---------------------

   --  Number of coarse time octets (1..4)
   type CUC_Coarse_Octets is range 1 .. 4;

   --  Number of fine time octets (0..3)
   type CUC_Fine_Octets is range 0 .. 3;

   --  CUC P-field time code ID (CCSDS 301.0-B-4 Section 3.2)
   --  1 = agency-defined epoch, 2 = CCSDS epoch (1958-01-01 TAI)
   type CUC_Time_Code_ID is range 1 .. 2;

   CUC_Agency_Epoch : constant CUC_Time_Code_ID := 1;
   CUC_CCSDS_Epoch  : constant CUC_Time_Code_ID := 2;

   --  CUC P-field identifies epoch, coarse/fine lengths
   type CUC_Preamble is record
      Time_Code  : CUC_Time_Code_ID  := CUC_Agency_Epoch;
      Coarse_Len : CUC_Coarse_Octets := 4;
      Fine_Len   : CUC_Fine_Octets   := 0;
   end record;

   --  Decoded CUC time value
   type CUC_Time is record
      Preamble   : CUC_Preamble;
      Coarse     : Interfaces.Unsigned_32 := 0;  --  seconds since epoch
      Fine       : Interfaces.Unsigned_32 := 0;  --  fractional (up to 24 bits)
   end record;

   --  Maximum CUC time code size: 1 (P-field) + 4 (coarse) + 3 (fine) = 8
   CUC_Max_Size : constant := 8;

   --  Minimum CUC time code size: 1 (P-field) + 1 (coarse) = 2
   CUC_Min_Size : constant := 2;

   type CUC_Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Pfield);

   type CUC_Decode_Result is record
      Status : CUC_Decode_Status := OK;
      Time   : CUC_Time;
      Length : SE_Offset := 0;  --  total bytes consumed
   end record;

   --  Decode a CUC time code with P-field from a byte buffer.
   function Decode_CUC (Data : Byte_Array) return CUC_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= CUC_Min_Size,
     Post =>
       (if Decode_CUC'Result.Status = OK then
          Decode_CUC'Result.Length in
            SE_Offset (CUC_Min_Size) .. SE_Offset (CUC_Max_Size));

   --  Decode a CUC time code without P-field (pre-agreed format).
   function Decode_CUC_Implicit
     (Data     : Byte_Array;
      Preamble : CUC_Preamble) return CUC_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >=
         SE_Offset (Preamble.Coarse_Len) +
         SE_Offset (Preamble.Fine_Len),
     Post =>
       Decode_CUC_Implicit'Result.Status = OK
       and then Decode_CUC_Implicit'Result.Length =
         SE_Offset (Preamble.Coarse_Len) +
         SE_Offset (Preamble.Fine_Len);

   --  Encode a CUC P-field byte from a preamble.
   function Encode_CUC_Pfield (P : CUC_Preamble) return Byte;

   --  Maximum value that fits in N coarse octets (1..4).
   function CUC_Coarse_Max (Len : CUC_Coarse_Octets)
     return Interfaces.Unsigned_32 is
     (case Len is
         when 1 => 16#FF#,
         when 2 => 16#FFFF#,
         when 3 => 16#FF_FFFF#,
         when 4 => Interfaces.Unsigned_32'Last);

   --  Maximum value that fits in N fine octets (0..3).
   function CUC_Fine_Max (Len : CUC_Fine_Octets)
     return Interfaces.Unsigned_32 is
     (case Len is
         when 0 => 0,
         when 1 => 16#FF#,
         when 2 => 16#FFFF#,
         when 3 => 16#FF_FFFF#);

   --  Encode a CUC time code with P-field.
   --  Returns the encoded bytes. Length depends on coarse/fine sizes.
   function Encode_CUC (T : CUC_Time) return Byte_Array
     with Pre =>
       T.Coarse <= CUC_Coarse_Max (T.Preamble.Coarse_Len)
       and then T.Fine <= CUC_Fine_Max (T.Preamble.Fine_Len),
     Post =>
       Encode_CUC'Result'Length =
         1 + SE_Offset (T.Preamble.Coarse_Len) +
         SE_Offset (T.Preamble.Fine_Len);

   ---------------------
   --  CDS Time Code  --
   ---------------------

   --  CDS epoch identifier
   type CDS_Epoch is (CCSDS_Epoch, Agency_Defined)
     with Size => 1;
   --  CCSDS_Epoch = 1958-01-01 00:00:00 TAI

   --  CDS day segment length
   type CDS_Day_Length is (Day_16_Bit, Day_24_Bit)
     with Size => 1;

   --  Decoded CDS time value
   type CDS_Time is record
      Epoch        : CDS_Epoch      := CCSDS_Epoch;
      Day_Len      : CDS_Day_Length := Day_16_Bit;
      Day          : Interfaces.Unsigned_32 := 0;  --  day count since epoch
      Milliseconds : Interfaces.Unsigned_32 := 0;  --  ms within day
      Has_Submilli : Boolean := False;
      Submilli     : Interfaces.Unsigned_16 := 0;  --  sub-ms (microseconds)
   end record;

   --  Maximum CDS size: 1 (P) + 3 (day) + 4 (ms) + 2 (sub-ms) = 10
   CDS_Max_Size : constant := 10;

   --  Minimum CDS size: 1 (P) + 2 (day) + 4 (ms) = 7
   CDS_Min_Size : constant := 7;

   type CDS_Decode_Status is
     (OK,
      Err_Truncated,
      Err_Invalid_Pfield,
      Err_Invalid_Time);

   type CDS_Decode_Result is record
      Status : CDS_Decode_Status := OK;
      Time   : CDS_Time;
      Length : SE_Offset := 0;  --  total bytes consumed
   end record;

   --  Decode a CDS time code with P-field from a byte buffer.
   function Decode_CDS (Data : Byte_Array) return CDS_Decode_Result
     with Pre =>
       Data'First >= 0
       and then Data'Last < SE_Offset'Last
       and then Data'Length >= CDS_Min_Size,
     Post =>
       (if Decode_CDS'Result.Status = OK then
          Decode_CDS'Result.Time.Milliseconds <= CDS_Max_Milliseconds
          and then Decode_CDS'Result.Length in
            SE_Offset (CDS_Min_Size) .. SE_Offset (CDS_Max_Size));

   --  Maximum day value for the selected day length.
   function CDS_Day_Max (Len : CDS_Day_Length)
     return Interfaces.Unsigned_32 is
     (case Len is
         when Day_16_Bit => 16#FFFF#,
         when Day_24_Bit => 16#FF_FFFF#);

   --  Encode a CDS P-field byte from time parameters.
   function Encode_CDS_Pfield (T : CDS_Time) return Byte;

   --  Maximum milliseconds in one day: 24 * 60 * 60 * 1000 - 1
   CDS_Max_Milliseconds : constant Interfaces.Unsigned_32 := 86_399_999;

   --  Encode a CDS time code with P-field.
   function Encode_CDS (T : CDS_Time) return Byte_Array
     with Pre =>
       T.Day <= CDS_Day_Max (T.Day_Len)
       and then T.Milliseconds <= CDS_Max_Milliseconds,
     Post =>
       Encode_CDS'Result'Length >= CDS_Min_Size
       and Encode_CDS'Result'Length <= CDS_Max_Size;

   pragma Inline (CUC_Coarse_Max, CUC_Fine_Max);
   pragma Inline (CDS_Day_Max);

end CCSDS.Time_Codes;
