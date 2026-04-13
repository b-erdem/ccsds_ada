--  Copyright (C) 2025 Baris Erdem <baris@erdem.dev>
--  SPDX-License-Identifier: Apache-2.0

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Streams;
with CCSDS;
with CCSDS.Space_Packets;

procedure Test_Space_Packets is

   package TIO renames Ada.Text_IO;
   package SE renames Ada.Streams;
   package SP renames CCSDS.Space_Packets;

   use type SE.Stream_Element;
   use type SE.Stream_Element_Offset;
   use type CCSDS.Decode_Status;
   use type CCSDS.Packet_Version_Number;
   use type CCSDS.Packet_Type_Id;
   use type CCSDS.Secondary_Header_Flag;
   use type CCSDS.APID_Type;
   use type CCSDS.Sequence_Flag;
   use type CCSDS.Sequence_Count_Type;
   use type CCSDS.Data_Length_Type;

   Passes : Natural := 0;
   Fails  : Natural := 0;

   procedure Check_Bool (Name : String; Expected, Actual : Boolean) is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Bool;

   procedure Check_Status
     (Name : String; Expected, Actual : CCSDS.Decode_Status)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Status;

   procedure Check_Version
     (Name : String;
      Expected, Actual : CCSDS.Packet_Version_Number)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Version;

   procedure Check_Type
     (Name : String; Expected, Actual : CCSDS.Packet_Type_Id)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Type;

   procedure Check_Sec_Hdr
     (Name : String; Expected, Actual : CCSDS.Secondary_Header_Flag)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Sec_Hdr;

   procedure Check_APID
     (Name : String; Expected, Actual : CCSDS.APID_Type)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_APID;

   procedure Check_Seq_Flag
     (Name : String; Expected, Actual : CCSDS.Sequence_Flag)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Seq_Flag;

   procedure Check_Seq_Count
     (Name : String; Expected, Actual : CCSDS.Sequence_Count_Type)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Seq_Count;

   procedure Check_Data_Len
     (Name : String; Expected, Actual : CCSDS.Data_Length_Type)
   is
   begin
      if Expected = Actual then
         Passes := Passes + 1;
      else
         TIO.Put_Line
           ("  FAIL: " & Name
            & " expected=" & Expected'Image
            & " actual=" & Actual'Image);
         Fails := Fails + 1;
      end if;
   end Check_Data_Len;

   procedure Check_Bytes
     (Name : String;
      Expected, Actual : CCSDS.Byte_Array)
   is
      Match : Boolean := Expected'Length = Actual'Length;
   begin
      if Match then
         for I in 0 .. Expected'Length - 1 loop
            if Expected (Expected'First + SE.Stream_Element_Offset (I))
               /= Actual (Actual'First + SE.Stream_Element_Offset (I))
            then
               Match := False;
               exit;
            end if;
         end loop;
      end if;

      if Match then
         Passes := Passes + 1;
      else
         TIO.Put ("  FAIL: " & Name & " expected=[");
         for I in Expected'Range loop
            TIO.Put (Expected (I)'Image);
         end loop;
         TIO.Put ("] actual=[");
         for I in Actual'Range loop
            TIO.Put (Actual (I)'Image);
         end loop;
         TIO.Put_Line ("]");
         Fails := Fails + 1;
      end if;
   end Check_Bytes;

   ---------------------------------------------------------------
   --  Test: Encode a minimal telemetry header
   ---------------------------------------------------------------
   procedure Test_Encode_Minimal_TM is
      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telemetry,
         Sec_Header  => CCSDS.Absent,
         App_Id      => 1,
         Seq_Flags   => CCSDS.Standalone,
         Seq_Count   => 0,
         Data_Length  => 5);
      Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
      Expected : constant CCSDS.Header_Bytes :=
        [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#05#];
   begin
      TIO.Put_Line ("  Encode minimal TM header:");
      Check_Bytes ("encode_tm", Expected, Encoded);
   end Test_Encode_Minimal_TM;

   ---------------------------------------------------------------
   --  Test: Decode the minimal telemetry packet from prompt
   ---------------------------------------------------------------
   procedure Test_Decode_Minimal_TM is
      --  Hex: 00 01 C0 00 00 05 01 02 03 04 05 06
      Data : constant CCSDS.Byte_Array (0 .. 11) :=
        [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#05#,
         16#01#, 16#02#, 16#03#, 16#04#, 16#05#, 16#06#];
      R : constant CCSDS.Header_Decode_Result :=
        SP.Decode_Header (Data);
   begin
      TIO.Put_Line ("  Decode minimal TM packet:");
      Check_Status ("status", CCSDS.OK, R.Status);
      Check_Version ("version", 0, R.Header.Version);
      Check_Type ("type", CCSDS.Telemetry, R.Header.Packet_Type);
      Check_Sec_Hdr ("sec_hdr", CCSDS.Absent, R.Header.Sec_Header);
      Check_APID ("apid", 1, R.Header.App_Id);
      Check_Seq_Flag ("seq_flags", CCSDS.Standalone, R.Header.Seq_Flags);
      Check_Seq_Count ("seq_count", 0, R.Header.Seq_Count);
      Check_Data_Len ("data_len", 5, R.Header.Data_Length);
   end Test_Decode_Minimal_TM;

   ---------------------------------------------------------------
   --  Test: Encode/decode a telecommand packet
   ---------------------------------------------------------------
   procedure Test_Telecommand_Packet is
      --  From prompt: Hex: 18 3F C0 00 00 03 AA BB CC DD
      --  Byte 0: 18 = Version 0, Type 1 (TC), SecHdr 0, APID high = 0
      --  But wait: 0x18 = 0001 1000
      --    Version = 000 = 0
      --    Type = 1 (TC)
      --    SecHdr = 1 ... hmm, let me recalculate.
      --  Actually 0x18 = 0001_1000:
      --    bits[7:5] = 000 (version 0)
      --    bit[4] = 1 (telecommand)
      --    bit[3] = 1 (sec header present)
      --    bits[2:0] = 000 (APID high 3 bits)
      --  0x3F = 0011_1111 (APID low 8 bits)
      --  So APID = 000_0011_1111 = 0x03F = 63
      --
      --  The prompt says APID = 0x83F but that's > 11 bits max (0x7FF).
      --  Let's use the correct interpretation: APID = 0x03F = 63
      --  with SecHdr = Present and Type = TC.

      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telecommand,
         Sec_Header  => CCSDS.Present,
         App_Id      => 16#03F#,
         Seq_Flags   => CCSDS.Standalone,
         Seq_Count   => 0,
         Data_Length  => 3);
      Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
      Expected : constant CCSDS.Header_Bytes :=
        [16#18#, 16#3F#, 16#C0#, 16#00#, 16#00#, 16#03#];
   begin
      TIO.Put_Line ("  Telecommand packet encode/decode:");
      Check_Bytes ("encode_tc", Expected, Encoded);

      --  Roundtrip
      declare
         R : constant CCSDS.Header_Decode_Result :=
           SP.Decode_Header (Encoded);
      begin
         Check_Status ("tc_status", CCSDS.OK, R.Status);
         Check_Type ("tc_type", CCSDS.Telecommand, R.Header.Packet_Type);
         Check_Sec_Hdr ("tc_sec", CCSDS.Present, R.Header.Sec_Header);
         Check_APID ("tc_apid", 16#03F#, R.Header.App_Id);
         Check_Seq_Flag ("tc_flags", CCSDS.Standalone, R.Header.Seq_Flags);
         Check_Data_Len ("tc_dlen", 3, R.Header.Data_Length);
      end;
   end Test_Telecommand_Packet;

   ---------------------------------------------------------------
   --  Test: Roundtrip encode -> decode -> compare
   ---------------------------------------------------------------
   procedure Test_Roundtrip is
      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telemetry,
         Sec_Header  => CCSDS.Present,
         App_Id      => 16#7FF#,
         Seq_Flags   => CCSDS.First_Segment,
         Seq_Count   => 16#3FFF#,
         Data_Length  => 16#FFFF#);
      Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
      R       : constant CCSDS.Header_Decode_Result :=
        SP.Decode_Header (Encoded);
   begin
      TIO.Put_Line ("  Roundtrip (max values):");
      Check_Status ("rt_status", CCSDS.OK, R.Status);
      Check_Version ("rt_version", H.Version, R.Header.Version);
      Check_Type ("rt_type", H.Packet_Type, R.Header.Packet_Type);
      Check_Sec_Hdr ("rt_sec", H.Sec_Header, R.Header.Sec_Header);
      Check_APID ("rt_apid", H.App_Id, R.Header.App_Id);
      Check_Seq_Flag ("rt_flags", H.Seq_Flags, R.Header.Seq_Flags);
      Check_Seq_Count ("rt_count", H.Seq_Count, R.Header.Seq_Count);
      Check_Data_Len ("rt_dlen", H.Data_Length, R.Header.Data_Length);
   end Test_Roundtrip;

   ---------------------------------------------------------------
   --  Test: Roundtrip with zero values
   ---------------------------------------------------------------
   procedure Test_Roundtrip_Zeros is
      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telemetry,
         Sec_Header  => CCSDS.Absent,
         App_Id      => 0,
         Seq_Flags   => CCSDS.Continuation,
         Seq_Count   => 0,
         Data_Length  => 0);
      Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
      R       : constant CCSDS.Header_Decode_Result :=
        SP.Decode_Header (Encoded);
   begin
      TIO.Put_Line ("  Roundtrip (zero values):");
      Check_Status ("rtz_status", CCSDS.OK, R.Status);
      Check_Version ("rtz_version", H.Version, R.Header.Version);
      Check_Type ("rtz_type", H.Packet_Type, R.Header.Packet_Type);
      Check_Sec_Hdr ("rtz_sec", H.Sec_Header, R.Header.Sec_Header);
      Check_APID ("rtz_apid", H.App_Id, R.Header.App_Id);
      Check_Seq_Flag ("rtz_flags", H.Seq_Flags, R.Header.Seq_Flags);
      Check_Seq_Count ("rtz_count", H.Seq_Count, R.Header.Seq_Count);
      Check_Data_Len ("rtz_dlen", H.Data_Length, R.Header.Data_Length);
   end Test_Roundtrip_Zeros;

   ---------------------------------------------------------------
   --  Test: Multi-segment sequence flags
   ---------------------------------------------------------------
   procedure Test_Sequence_Flags is
      type Flag_Test is record
         Flag     : CCSDS.Sequence_Flag;
         Expected : SE.Stream_Element;
      end record;

      Tests : constant array (1 .. 4) of Flag_Test :=
        [(CCSDS.Continuation, 16#00#),
         (CCSDS.First_Segment, 16#40#),
         (CCSDS.Last_Segment, 16#80#),
         (CCSDS.Standalone, 16#C0#)];
   begin
      TIO.Put_Line ("  Sequence flags encoding:");
      for T of Tests loop
         declare
            H : constant CCSDS.Space_Packet_Header :=
              (Version     => 0,
               Packet_Type => CCSDS.Telemetry,
               Sec_Header  => CCSDS.Absent,
               App_Id      => 0,
               Seq_Flags   => T.Flag,
               Seq_Count   => 0,
               Data_Length  => 0);
            Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
         begin
            Check_Bool
              ("seq_flag_" & T.Flag'Image,
               True,
               Encoded (2) = T.Expected);
         end;
      end loop;
   end Test_Sequence_Flags;

   ---------------------------------------------------------------
   --  Test: Extract functions
   ---------------------------------------------------------------
   procedure Test_Extract_Functions is
      Data : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#18#, 16#3F#, 16#C0#, 16#00#, 16#00#, 16#03#];
   begin
      TIO.Put_Line ("  Extract functions:");
      Check_APID ("extract_apid", 16#03F#, SP.Extract_APID (Data));
      Check_Seq_Count ("extract_seq", 0, SP.Extract_Seq_Count (Data));
      Check_Type
        ("extract_type", CCSDS.Telecommand, SP.Extract_Packet_Type (Data));
      Check_Seq_Flag
        ("extract_flags", CCSDS.Standalone, SP.Extract_Seq_Flags (Data));
   end Test_Extract_Functions;

   ---------------------------------------------------------------
   --  Test: Is_Valid_Packet
   ---------------------------------------------------------------
   procedure Test_Validation is
   begin
      TIO.Put_Line ("  Packet validation:");

      --  Valid packet: 6-byte header + 6 bytes data (DL=5)
      declare
         Valid : constant CCSDS.Byte_Array (0 .. 11) :=
           [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#05#,
            16#01#, 16#02#, 16#03#, 16#04#, 16#05#, 16#06#];
      begin
         Check_Bool ("valid_packet", True, SP.Is_Valid_Packet (Valid));
      end;

      --  Too short (only 5 bytes)
      declare
         Short : constant CCSDS.Byte_Array (0 .. 4) :=
           [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#];
      begin
         Check_Bool ("too_short", False, SP.Is_Valid_Packet (Short));
      end;

      --  Bad version (version = 1)
      declare
         Bad_V : constant CCSDS.Byte_Array (0 .. 7) :=
           [16#20#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#01#,
            16#AA#, 16#BB#];
      begin
         Check_Bool ("bad_version", False, SP.Is_Valid_Packet (Bad_V));
      end;

      --  Data length says 10 bytes but only 2 provided
      declare
         Truncated : constant CCSDS.Byte_Array (0 .. 7) :=
           [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#09#,
            16#AA#, 16#BB#];
      begin
         Check_Bool
           ("data_truncated", False, SP.Is_Valid_Packet (Truncated));
      end;

      --  Header-only packet (DL=0 means 1 byte of data)
      declare
         Hdr_Only : constant CCSDS.Byte_Array (0 .. 6) :=
           [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#00#,
            16#FF#];
      begin
         Check_Bool ("header_plus_one", True, SP.Is_Valid_Packet (Hdr_Only));
      end;
   end Test_Validation;

   ---------------------------------------------------------------
   --  Test: Idle packet (APID = 0x7FF per CCSDS 133.0-B-1)
   ---------------------------------------------------------------
   procedure Test_Idle_Packets is
   begin
      TIO.Put_Line ("  Idle packet APIDs:");
      Check_APID ("idle_apid", CCSDS.APID_Idle, 16#7FF#);

      --  Encode/decode idle packet
      declare
         H : constant CCSDS.Space_Packet_Header :=
           (Version     => 0,
            Packet_Type => CCSDS.Telemetry,
            Sec_Header  => CCSDS.Absent,
            App_Id      => CCSDS.APID_Idle,
            Seq_Flags   => CCSDS.Standalone,
            Seq_Count   => 0,
            Data_Length  => 0);
         Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
         R       : constant CCSDS.Header_Decode_Result :=
           SP.Decode_Header (Encoded);
      begin
         Check_Status ("idle_status", CCSDS.OK, R.Status);
         Check_APID ("idle_apid_rt", CCSDS.APID_Idle, R.Header.App_Id);
      end;
   end Test_Idle_Packets;

   ---------------------------------------------------------------
   --  Test: Various APID values
   ---------------------------------------------------------------
   procedure Test_APID_Values is
      type APID_Test is record
         Value : CCSDS.APID_Type;
      end record;

      Tests : constant array (1 .. 5) of APID_Test :=
        [(Value => 0),
         (Value => 1),
         (Value => 16#100#),
         (Value => 16#400#),
         (Value => 16#7FF#)];
   begin
      TIO.Put_Line ("  APID roundtrip values:");
      for T of Tests loop
         declare
            H : constant CCSDS.Space_Packet_Header :=
              (Version     => 0,
               Packet_Type => CCSDS.Telemetry,
               Sec_Header  => CCSDS.Absent,
               App_Id      => T.Value,
               Seq_Flags   => CCSDS.Standalone,
               Seq_Count   => 0,
               Data_Length  => 0);
            Encoded : constant CCSDS.Header_Bytes := SP.Encode_Header (H);
            R       : constant CCSDS.Header_Decode_Result :=
              SP.Decode_Header (Encoded);
         begin
            Check_APID
              ("apid_" & T.Value'Image, T.Value, R.Header.App_Id);
         end;
      end loop;
   end Test_APID_Values;

   ---------------------------------------------------------------
   --  Test: Decode_Header rejects invalid version
   ---------------------------------------------------------------
   procedure Test_Decode_Invalid_Version is
      --  Version = 1 (0x20 = 001_0_0_000)
      Data : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#20#, 16#00#, 16#C0#, 16#00#, 16#00#, 16#00#];
      R : constant CCSDS.Header_Decode_Result :=
        SP.Decode_Header (Data);
   begin
      TIO.Put_Line ("  Decode invalid version:");
      Check_Status
        ("bad_version", CCSDS.Err_Invalid_Version, R.Status);
      Check_Version ("parsed_ver", 1, R.Header.Version);
   end Test_Decode_Invalid_Version;

   ---------------------------------------------------------------
   --  Test: Encode_Packet / Decode_Packet roundtrip
   ---------------------------------------------------------------
   procedure Test_Full_Packet_Roundtrip is
      Payload : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#01#, 16#02#, 16#03#, 16#04#, 16#05#, 16#06#];
      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telemetry,
         Sec_Header  => CCSDS.Absent,
         App_Id      => 42,
         Seq_Flags   => CCSDS.Standalone,
         Seq_Count   => 7,
         Data_Length  => 5);  --  Payload'Length - 1 = 5
      Encoded : constant CCSDS.Byte_Array := SP.Encode_Packet (H, Payload);
      R : constant CCSDS.Packet_Decode_Result := SP.Decode_Packet (Encoded);
   begin
      TIO.Put_Line ("  Full packet roundtrip:");
      Check_Bool ("pkt_len", True, Encoded'Length = 12);
      Check_Status ("pkt_status", CCSDS.OK, R.Status);
      Check_APID ("pkt_apid", 42, R.Header.App_Id);
      Check_Seq_Count ("pkt_seq", 7, R.Header.Seq_Count);
      Check_Data_Len ("pkt_dlen", 5, R.Header.Data_Length);
      --  Verify data field references the right range
      Check_Bool
        ("pkt_data_first", True, R.Data_First = 6);
      Check_Bool
        ("pkt_data_last", True, R.Data_Last = 11);
      --  Verify data content
      Check_Bytes
        ("pkt_data",
         Payload,
         Encoded (R.Data_First .. R.Data_Last));
   end Test_Full_Packet_Roundtrip;

   ---------------------------------------------------------------
   --  Test: Decode_Packet with truncated data
   ---------------------------------------------------------------
   procedure Test_Decode_Packet_Truncated is
   begin
      TIO.Put_Line ("  Decode_Packet edge cases:");

      --  Too short for header
      declare
         Short : constant CCSDS.Byte_Array (0 .. 3) :=
           [16#00#, 16#01#, 16#C0#, 16#00#];
         R : constant CCSDS.Packet_Decode_Result :=
           SP.Decode_Packet (Short);
      begin
         Check_Status ("pkt_too_short", CCSDS.Err_Truncated, R.Status);
      end;

      --  Header OK but data truncated (DL=5 means 6 bytes, only 2 present)
      declare
         Trunc : constant CCSDS.Byte_Array (0 .. 7) :=
           [16#00#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#05#,
            16#AA#, 16#BB#];
         R : constant CCSDS.Packet_Decode_Result :=
           SP.Decode_Packet (Trunc);
      begin
         Check_Status
           ("pkt_data_trunc", CCSDS.Err_Data_Truncated, R.Status);
      end;

      --  Invalid version in full packet decode
      declare
         Bad_V : constant CCSDS.Byte_Array (0 .. 7) :=
           [16#20#, 16#01#, 16#C0#, 16#00#, 16#00#, 16#01#,
            16#AA#, 16#BB#];
         R : constant CCSDS.Packet_Decode_Result :=
           SP.Decode_Packet (Bad_V);
      begin
         Check_Status
           ("pkt_bad_version", CCSDS.Err_Invalid_Version, R.Status);
      end;
   end Test_Decode_Packet_Truncated;

   ---------------------------------------------------------------
   --  Test: Expected_Packet_Length
   ---------------------------------------------------------------
   procedure Test_Expected_Length is
   begin
      TIO.Put_Line ("  Expected packet length:");
      Check_Bool
        ("len_dl0",
         True,
         SP.Expected_Packet_Length (0) = 7);
      Check_Bool
        ("len_dl5",
         True,
         SP.Expected_Packet_Length (5) = 12);
      Check_Bool
        ("len_dl_max",
         True,
         SP.Expected_Packet_Length (16#FFFF#) = 65542);
   end Test_Expected_Length;

   ---------------------------------------------------------------
   --  Test: Version 7 (Encap) rejected by space packet decoder
   ---------------------------------------------------------------
   procedure Test_Decode_Version_7 is
      --  Version = 7 (0xE0 = 111_0_0_000): Encap packet, not space packet
      Data : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#E0#, 16#00#, 16#C0#, 16#00#, 16#00#, 16#00#];
      R : constant CCSDS.Header_Decode_Result :=
        SP.Decode_Header (Data);
   begin
      TIO.Put_Line ("  Decode version 7 (Encap) rejected:");
      Check_Status
        ("ver7_reject", CCSDS.Err_Invalid_Version, R.Status);
      Check_Version ("ver7_parsed", 7, R.Header.Version);
   end Test_Decode_Version_7;

   ---------------------------------------------------------------
   --  Test: Max-length packet roundtrip (65536 bytes data)
   ---------------------------------------------------------------
   procedure Test_Max_Length_Packet is
      H : constant CCSDS.Space_Packet_Header :=
        (Version     => 0,
         Packet_Type => CCSDS.Telemetry,
         Sec_Header  => CCSDS.Absent,
         App_Id      => 1,
         Seq_Flags   => CCSDS.Standalone,
         Seq_Count   => 0,
         Data_Length  => 16#FFFF#);
      Payload : constant CCSDS.Byte_Array (0 .. 65535) :=
        [others => 16#AA#];
      Encoded : constant CCSDS.Byte_Array :=
        SP.Encode_Packet (H, Payload);
      R : constant CCSDS.Packet_Decode_Result :=
        SP.Decode_Packet (Encoded);
   begin
      TIO.Put_Line ("  Max-length packet roundtrip:");
      Check_Bool ("maxpkt_len", True, Encoded'Length = 65542);
      Check_Status ("maxpkt_status", CCSDS.OK, R.Status);
      Check_Data_Len ("maxpkt_dlen", 16#FFFF#, R.Header.Data_Length);
      Check_Bool ("maxpkt_first", True, R.Data_First = 6);
      Check_Bool ("maxpkt_last", True, R.Data_Last = 65541);
   end Test_Max_Length_Packet;

begin
   TIO.Put_Line ("CCSDS Space Packet Tests");
   TIO.Put_Line ("========================");

   Test_Encode_Minimal_TM;
   Test_Decode_Minimal_TM;
   Test_Telecommand_Packet;
   Test_Roundtrip;
   Test_Roundtrip_Zeros;
   Test_Sequence_Flags;
   Test_Extract_Functions;
   Test_Validation;
   Test_Idle_Packets;
   Test_APID_Values;
   Test_Decode_Invalid_Version;
   Test_Full_Packet_Roundtrip;
   Test_Decode_Packet_Truncated;
   Test_Expected_Length;
   Test_Decode_Version_7;
   Test_Max_Length_Packet;

   TIO.Put_Line ("========================");
   TIO.Put_Line (Passes'Image & " passed," & Fails'Image & " failed");

   if Fails > 0 then
      TIO.Put_Line ("SOME TESTS FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else
      TIO.Put_Line ("ALL TESTS PASSED");
   end if;
end Test_Space_Packets;
