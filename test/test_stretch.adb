--  Copyright (C) 2025 Baris Erdem <baris@erdem.dev>
--  SPDX-License-Identifier: Apache-2.0

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Streams;
with Interfaces;
with CCSDS;
with CCSDS.AOS_Frames;
with CCSDS.Encap_Packets;
with CCSDS.CFDP;
with CCSDS.SLE;

procedure Test_Stretch is

   package TIO renames Ada.Text_IO;
   package SE renames Ada.Streams;
   package AOS renames CCSDS.AOS_Frames;
   package Encap renames CCSDS.Encap_Packets;
   package CFDP renames CCSDS.CFDP;

   use type SE.Stream_Element_Offset;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_64;
   use type AOS.AOS_Decode_Status;
   use type AOS.Frame_Version_Number;
   use type AOS.Spacecraft_ID;
   use type AOS.Virtual_Channel_ID;
   use type AOS.Frame_Count_Type;
   use type AOS.Replay_Flag;
   use type AOS.VC_Count_Usage;
   use type AOS.VC_Count_Cycle;
   use type Encap.Encap_Decode_Status;
   use type Encap.Encap_Protocol_ID;
   use type Encap.Length_Of_Length;
   use type Encap.Protocol_ID_Extension;
   use type CFDP.CFDP_Decode_Status;
   use type CFDP.CFDP_Version;
   use type CFDP.PDU_Type;
   use type CFDP.Direction;
   use type CFDP.Transmission_Mode;
   use type CFDP.CRC_Flag;
   use type CFDP.Large_File_Flag;
   use type CFDP.Entity_ID_Length;
   use type CFDP.Transaction_Seq_Length;
   use type CCSDS.SLE.Service_Type;
   use type CCSDS.SLE.Link_Direction;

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

   ---------------------------------------------------------------
   --  AOS Transfer Frame Tests
   ---------------------------------------------------------------
   procedure Test_AOS_Encode_Decode is
      H : constant AOS.AOS_Frame_Header :=
        (Version     => AOS.AOS_Version,
         SCID        => 42,
         VCID        => 7,
         Frame_Count => 16#123456#,
         Signaling   => (Replay      => AOS.Not_Replay,
                         Count_Usage => AOS.Nominal,
                         Count_Cycle => 5));
      Encoded : constant AOS.AOS_Header_Bytes := AOS.Encode_Header (H);
      R : constant AOS.AOS_Header_Decode_Result :=
        AOS.Decode_Header (Encoded);
   begin
      TIO.Put_Line ("  AOS encode/decode roundtrip:");
      Check_Bool ("aos_status", True, R.Status = AOS.OK);
      Check_Bool ("aos_version", True,
                  R.Header.Version = AOS.AOS_Version);
      Check_Bool ("aos_scid", True, R.Header.SCID = 42);
      Check_Bool ("aos_vcid", True, R.Header.VCID = 7);
      Check_Bool ("aos_fcount", True,
                  R.Header.Frame_Count = 16#123456#);
      Check_Bool ("aos_replay", True,
                  R.Header.Signaling.Replay = AOS.Not_Replay);
      Check_Bool ("aos_usage", True,
                  R.Header.Signaling.Count_Usage = AOS.Nominal);
      Check_Bool ("aos_cycle", True,
                  R.Header.Signaling.Count_Cycle = 5);
   end Test_AOS_Encode_Decode;

   procedure Test_AOS_Extract is
      H : constant AOS.AOS_Frame_Header :=
        (Version     => AOS.AOS_Version,
         SCID        => 200,
         VCID        => 63,
         Frame_Count => 0,
         Signaling   => (others => <>));
      Encoded : constant AOS.AOS_Header_Bytes := AOS.Encode_Header (H);
   begin
      TIO.Put_Line ("  AOS extract functions:");
      Check_Bool ("aos_ex_scid", True,
                  AOS.Extract_SCID (Encoded) = 200);
      Check_Bool ("aos_ex_vcid", True,
                  AOS.Extract_VCID (Encoded) = 63);
      Check_Bool ("aos_valid", True,
                  AOS.Is_Valid_Frame (Encoded));
   end Test_AOS_Extract;

   procedure Test_AOS_Invalid_Version is
      --  Version = 0 (not AOS which expects 1)
      Data : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#00#, 16#00#, 16#00#, 16#00#, 16#00#, 16#00#];
      R : constant AOS.AOS_Header_Decode_Result :=
        AOS.Decode_Header (Data);
   begin
      TIO.Put_Line ("  AOS invalid version:");
      Check_Bool ("aos_bad_ver", True,
                  R.Status = AOS.Err_Invalid_Version);
      Check_Bool ("aos_bad_valid", True,
                  not AOS.Is_Valid_Frame (Data));
   end Test_AOS_Invalid_Version;

   ---------------------------------------------------------------
   --  Encapsulation Packet Tests
   ---------------------------------------------------------------
   procedure Test_Encap_Encode_Decode is
      H : constant Encap.Encap_Packet_Header :=
        (Protocol     => Encap.Encap_IPv4,
         Len_Of_Len   => Encap.LOL_2,
         User_Defined => 5,
         Proto_Ext    => 2,
         CCSDS_Field  => 16#ABCD#);
      Encoded : constant Encap.Encap_Header_Bytes :=
        Encap.Encode_Header (H);
      R : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Encoded);
   begin
      TIO.Put_Line ("  Encap encode/decode roundtrip:");
      Check_Bool ("encap_status", True, R.Status = Encap.OK);
      Check_Bool ("encap_proto", True,
                  R.Header.Protocol = Encap.Encap_IPv4);
      Check_Bool ("encap_lol", True,
                  R.Header.Len_Of_Len = Encap.LOL_2);
      Check_Bool ("encap_ud", True,
                  R.Header.User_Defined = 5);
      Check_Bool ("encap_pe", True,
                  R.Header.Proto_Ext = 2);
      Check_Bool ("encap_cf", True,
                  R.Header.CCSDS_Field = 16#ABCD#);
   end Test_Encap_Encode_Decode;

   procedure Test_Encap_Is_Encap is
      --  Version 7 (111) in top 3 bits: 0xE0 | something
      Data_Encap : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#E2#, 16#00#, 16#00#, 16#00#];
      Data_Space : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#00#, 16#00#, 16#00#, 16#00#];
   begin
      TIO.Put_Line ("  Encap packet detection:");
      Check_Bool ("is_encap", True,
                  Encap.Is_Encap_Packet (Data_Encap));
      Check_Bool ("not_encap", True,
                  not Encap.Is_Encap_Packet (Data_Space));
   end Test_Encap_Is_Encap;

   procedure Test_Encap_Invalid_Version is
      --  Version 0 (Space Packet version)
      Data : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#00#, 16#00#, 16#00#, 16#00#];
      R : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Data);
   begin
      TIO.Put_Line ("  Encap invalid version:");
      Check_Bool ("encap_bad_ver", True,
                  R.Status = Encap.Err_Invalid_Version);
   end Test_Encap_Invalid_Version;

   ---------------------------------------------------------------
   --  CFDP PDU Header Tests
   ---------------------------------------------------------------
   procedure Test_CFDP_Encode_Decode is
      H : constant CFDP.CFDP_PDU_Header :=
        (Version         => CFDP.Current_CFDP_Version,
         PDU_Kind        => CFDP.File_Directive,
         Dir             => CFDP.Toward_Receiver,
         Trans_Mode      => CFDP.Acknowledged,
         CRC             => CFDP.CRC_Not_Present,
         Large_File      => CFDP.Small_File,
         Data_Field_Len  => 100,
         Seg_Control     => CFDP.Boundaries_Preserved,
         Entity_Len      => 2,
         Seg_Meta        => CFDP.Not_Present,
         Trans_Seq_Len   => 2,
         Source_Entity   => 16#0001#,
         Transaction_Seq => 16#0042#,
         Dest_Entity     => 16#0002#);
      Encoded : constant CCSDS.Byte_Array :=
        CFDP.Encode_PDU_Header (H);
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Encoded);
   begin
      TIO.Put_Line ("  CFDP encode/decode roundtrip:");
      Check_Bool ("cfdp_status", True, R.Status = CFDP.OK);
      Check_Bool ("cfdp_version", True,
                  R.Header.Version = CFDP.Current_CFDP_Version);
      Check_Bool ("cfdp_type", True,
                  R.Header.PDU_Kind = CFDP.File_Directive);
      Check_Bool ("cfdp_dir", True,
                  R.Header.Dir = CFDP.Toward_Receiver);
      Check_Bool ("cfdp_mode", True,
                  R.Header.Trans_Mode = CFDP.Acknowledged);
      Check_Bool ("cfdp_crc", True,
                  R.Header.CRC = CFDP.CRC_Not_Present);
      Check_Bool ("cfdp_large", True,
                  R.Header.Large_File = CFDP.Small_File);
      Check_Bool ("cfdp_dfl", True,
                  R.Header.Data_Field_Len = 100);
      Check_Bool ("cfdp_entity_len", True,
                  R.Header.Entity_Len = 2);
      Check_Bool ("cfdp_tsn_len", True,
                  R.Header.Trans_Seq_Len = 2);
      Check_Bool ("cfdp_src", True,
                  R.Header.Source_Entity = 16#0001#);
      Check_Bool ("cfdp_tsn", True,
                  R.Header.Transaction_Seq = 16#0042#);
      Check_Bool ("cfdp_dst", True,
                  R.Header.Dest_Entity = 16#0002#);
      Check_Bool ("cfdp_hdr_len", True, R.Header_Len = 10);
   end Test_CFDP_Encode_Decode;

   procedure Test_CFDP_Large_Entities is
      H : constant CFDP.CFDP_PDU_Header :=
        (Version         => CFDP.Current_CFDP_Version,
         PDU_Kind        => CFDP.File_Data,
         Dir             => CFDP.Toward_Sender,
         Trans_Mode      => CFDP.Unacknowledged,
         CRC             => CFDP.CRC_Present,
         Large_File      => CFDP.Large_File,
         Data_Field_Len  => 1024,
         Seg_Control     => CFDP.Boundaries_Not_Preserved,
         Entity_Len      => 4,
         Seg_Meta        => CFDP.Present,
         Trans_Seq_Len   => 4,
         Source_Entity   => 16#DEADBEEF#,
         Transaction_Seq => 16#12345678#,
         Dest_Entity     => 16#CAFEBABE#);
      Encoded : constant CCSDS.Byte_Array :=
        CFDP.Encode_PDU_Header (H);
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Encoded);
   begin
      TIO.Put_Line ("  CFDP large entity IDs:");
      Check_Bool ("cfdp_lg_status", True, R.Status = CFDP.OK);
      Check_Bool ("cfdp_lg_type", True,
                  R.Header.PDU_Kind = CFDP.File_Data);
      Check_Bool ("cfdp_lg_dir", True,
                  R.Header.Dir = CFDP.Toward_Sender);
      Check_Bool ("cfdp_lg_mode", True,
                  R.Header.Trans_Mode = CFDP.Unacknowledged);
      Check_Bool ("cfdp_lg_crc", True,
                  R.Header.CRC = CFDP.CRC_Present);
      Check_Bool ("cfdp_lg_large", True,
                  R.Header.Large_File = CFDP.Large_File);
      Check_Bool ("cfdp_lg_src", True,
                  R.Header.Source_Entity = 16#DEADBEEF#);
      Check_Bool ("cfdp_lg_tsn", True,
                  R.Header.Transaction_Seq = 16#12345678#);
      Check_Bool ("cfdp_lg_dst", True,
                  R.Header.Dest_Entity = 16#CAFEBABE#);
      Check_Bool ("cfdp_lg_hdr_len", True, R.Header_Len = 16);
   end Test_CFDP_Large_Entities;

   procedure Test_CFDP_Invalid_Version is
      --  Version = 000 (invalid, should be 001)
      Data : constant CCSDS.Byte_Array (0 .. 9) :=
        [16#00#, 16#00#, 16#64#, 16#10#,
         16#00#, 16#01#, 16#00#, 16#42#, 16#00#, 16#02#];
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Data);
   begin
      TIO.Put_Line ("  CFDP invalid version:");
      Check_Bool ("cfdp_bad_ver", True,
                  R.Status = CFDP.Err_Invalid_Version);
   end Test_CFDP_Invalid_Version;

   procedure Test_CFDP_Is_PDU is
      --  Version 001 in top 3 bits: 0x20
      Data_CFDP : constant CCSDS.Byte_Array (0 .. 0) := [16#20#];
      Data_Other : constant CCSDS.Byte_Array (0 .. 0) := [16#00#];
   begin
      TIO.Put_Line ("  CFDP PDU detection:");
      Check_Bool ("is_cfdp", True, CFDP.Is_CFDP_PDU (Data_CFDP));
      Check_Bool ("not_cfdp", True, not CFDP.Is_CFDP_PDU (Data_Other));
   end Test_CFDP_Is_PDU;

   ---------------------------------------------------------------
   --  SLE Type Tests
   ---------------------------------------------------------------
   procedure Test_SLE_Types is
      use CCSDS.SLE;
   begin
      TIO.Put_Line ("  SLE service directions:");
      Check_Bool ("raf_return", True,
                  Direction_Of (RAF) = Return_Link);
      Check_Bool ("rcf_return", True,
                  Direction_Of (RCF) = Return_Link);
      Check_Bool ("rocf_return", True,
                  Direction_Of (ROCF) = Return_Link);
      Check_Bool ("roff_return", True,
                  Direction_Of (ROFF) = Return_Link);
      Check_Bool ("cltu_forward", True,
                  Direction_Of (CLTU) = Forward_Link);
      Check_Bool ("fsp_forward", True,
                  Direction_Of (FSP) = Forward_Link);
   end Test_SLE_Types;

   procedure Test_AOS_Reserved_Spare is
      --  Valid AOS header but with reserved spare bits set (bits 42-43)
      --  Byte 5: 0x30 = 00_11_0000 (spare bits = 11, not 00)
      --  Bytes 0-1: version=1, SCID=0, VCID=0
      Data : constant CCSDS.Byte_Array (0 .. 5) :=
        [16#40#, 16#00#, 16#00#, 16#00#, 16#00#, 16#30#];
      R : constant AOS.AOS_Header_Decode_Result :=
        AOS.Decode_Header (Data);
   begin
      TIO.Put_Line ("  AOS reserved spare bits:");
      Check_Bool ("aos_spare", True,
                  R.Status = AOS.Err_Reserved_Spare);
   end Test_AOS_Reserved_Spare;

   procedure Test_Encap_Reserved_LOL is
      --  Valid Encap header (version=7) but with reserved LOL value
      --  Byte 0: 0xE0 = 111_0000_0 (version=7, proto=0, LOL high=0)
      --  Byte 1: 0xC0 = 11_0000_00 (LOL low=11 => LOL=011, reserved)
      Data_011 : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#E0#, 16#C0#, 16#00#, 16#00#];
      R_011 : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Data_011);
      --  LOL = 101: Byte 0 bit0=1, Byte 1 bits7:6=01 => 0xE1, 0x40
      Data_101 : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#E1#, 16#40#, 16#00#, 16#00#];
      R_101 : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Data_101);
   begin
      TIO.Put_Line ("  Encap reserved LOL encodings:");
      Check_Bool ("encap_lol_011", True,
                  R_011.Status = Encap.Err_Reserved_LOL);
      Check_Bool ("encap_lol_101", True,
                  R_101.Status = Encap.Err_Reserved_LOL);
   end Test_Encap_Reserved_LOL;

   procedure Test_Encap_Reserved_LOL_110_111 is
      --  LOL = 110: Byte 0 bit0=1, Byte 1 bits7:6=10 => 0xE1, 0x80
      Data_110 : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#E1#, 16#80#, 16#00#, 16#00#];
      R_110 : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Data_110);
      --  LOL = 111: Byte 0 bit0=1, Byte 1 bits7:6=11 => 0xE1, 0xC0
      Data_111 : constant CCSDS.Byte_Array (0 .. 3) :=
        [16#E1#, 16#C0#, 16#00#, 16#00#];
      R_111 : constant Encap.Encap_Decode_Result :=
        Encap.Decode_Header (Data_111);
   begin
      TIO.Put_Line ("  Encap reserved LOL 110/111:");
      Check_Bool ("encap_lol_110", True,
                  R_110.Status = Encap.Err_Reserved_LOL);
      Check_Bool ("encap_lol_111", True,
                  R_111.Status = Encap.Err_Reserved_LOL);
   end Test_Encap_Reserved_LOL_110_111;

   procedure Test_Encap_LOL_Roundtrips is
   begin
      TIO.Put_Line ("  Encap LOL roundtrips:");
      --  LOL_Variable
      declare
         H : constant Encap.Encap_Packet_Header :=
           (Protocol     => Encap.Encap_Idle,
            Len_Of_Len   => Encap.LOL_Variable,
            User_Defined => 0,
            Proto_Ext    => 0,
            CCSDS_Field  => 0);
         Enc : constant Encap.Encap_Header_Bytes := Encap.Encode_Header (H);
         R   : constant Encap.Encap_Decode_Result := Encap.Decode_Header (Enc);
      begin
         Check_Bool ("lol_var_ok", True, R.Status = Encap.OK);
         Check_Bool ("lol_var_rt", True,
                     R.Header.Len_Of_Len = Encap.LOL_Variable);
      end;
      --  LOL_1
      declare
         H : constant Encap.Encap_Packet_Header :=
           (Protocol     => Encap.Encap_IPv4,
            Len_Of_Len   => Encap.LOL_1,
            User_Defined => 0,
            Proto_Ext    => 0,
            CCSDS_Field  => 0);
         Enc : constant Encap.Encap_Header_Bytes := Encap.Encode_Header (H);
         R   : constant Encap.Encap_Decode_Result := Encap.Decode_Header (Enc);
      begin
         Check_Bool ("lol_1_ok", True, R.Status = Encap.OK);
         Check_Bool ("lol_1_rt", True,
                     R.Header.Len_Of_Len = Encap.LOL_1);
      end;
      --  LOL_4
      declare
         H : constant Encap.Encap_Packet_Header :=
           (Protocol     => Encap.Encap_IPv6,
            Len_Of_Len   => Encap.LOL_4,
            User_Defined => 15,
            Proto_Ext    => 3,
            CCSDS_Field  => 16#FFFF#);
         Enc : constant Encap.Encap_Header_Bytes := Encap.Encode_Header (H);
         R   : constant Encap.Encap_Decode_Result := Encap.Decode_Header (Enc);
      begin
         Check_Bool ("lol_4_ok", True, R.Status = Encap.OK);
         Check_Bool ("lol_4_rt", True,
                     R.Header.Len_Of_Len = Encap.LOL_4);
         Check_Bool ("lol_4_ud", True, R.Header.User_Defined = 15);
         Check_Bool ("lol_4_pe", True, R.Header.Proto_Ext = 3);
         Check_Bool ("lol_4_cf", True, R.Header.CCSDS_Field = 16#FFFF#);
      end;
   end Test_Encap_LOL_Roundtrips;

   ---------------------------------------------------------------
   --  AOS Boundary Value Tests
   ---------------------------------------------------------------
   procedure Test_AOS_Boundary_Values is
   begin
      TIO.Put_Line ("  AOS boundary values:");
      --  SCID=0, VCID=0, Frame_Count=0
      declare
         H : constant AOS.AOS_Frame_Header :=
           (Version     => AOS.AOS_Version,
            SCID        => 0,
            VCID        => 0,
            Frame_Count => 0,
            Signaling   => (Replay      => AOS.Not_Replay,
                            Count_Usage => AOS.Nominal,
                            Count_Cycle => 0));
         Enc : constant AOS.AOS_Header_Bytes := AOS.Encode_Header (H);
         R   : constant AOS.AOS_Header_Decode_Result :=
           AOS.Decode_Header (Enc);
      begin
         Check_Bool ("aos_zero_ok", True, R.Status = AOS.OK);
         Check_Bool ("aos_zero_scid", True, R.Header.SCID = 0);
         Check_Bool ("aos_zero_vcid", True, R.Header.VCID = 0);
         Check_Bool ("aos_zero_fc", True, R.Header.Frame_Count = 0);
      end;
      --  SCID=255 (max), VCID=63 (max), Frame_Count=0xFFFFFF (max)
      declare
         H : constant AOS.AOS_Frame_Header :=
           (Version     => AOS.AOS_Version,
            SCID        => 255,
            VCID        => 63,
            Frame_Count => 16#FFFFFF#,
            Signaling   => (Replay      => AOS.Replay,
                            Count_Usage => AOS.Redundant,
                            Count_Cycle => 15));
         Enc : constant AOS.AOS_Header_Bytes := AOS.Encode_Header (H);
         R   : constant AOS.AOS_Header_Decode_Result :=
           AOS.Decode_Header (Enc);
      begin
         Check_Bool ("aos_max_ok", True, R.Status = AOS.OK);
         Check_Bool ("aos_max_scid", True, R.Header.SCID = 255);
         Check_Bool ("aos_max_vcid", True, R.Header.VCID = 63);
         Check_Bool ("aos_max_fc", True,
                     R.Header.Frame_Count = 16#FFFFFF#);
         Check_Bool ("aos_max_replay", True,
                     R.Header.Signaling.Replay = AOS.Replay);
         Check_Bool ("aos_max_usage", True,
                     R.Header.Signaling.Count_Usage = AOS.Redundant);
         Check_Bool ("aos_max_cycle", True,
                     R.Header.Signaling.Count_Cycle = 15);
      end;
   end Test_AOS_Boundary_Values;

   ---------------------------------------------------------------
   --  CFDP Truncated Input Test
   ---------------------------------------------------------------
   procedure Test_CFDP_Truncated is
      --  7 bytes minimum, but entity/seq lengths need more
      --  Build a header that says entity_len=4, seq_len=4 => needs 4+12=16
      --  but provide only 7 bytes (minimum to pass precondition)
      Data : constant CCSDS.Byte_Array (0 .. 6) :=
        [16#20#, 16#00#, 16#00#, 16#33#,
         16#00#, 16#00#, 16#00#];
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Data);
   begin
      TIO.Put_Line ("  CFDP truncated input:");
      Check_Bool ("cfdp_trunc", True,
                  R.Status = CFDP.Err_Truncated);
   end Test_CFDP_Truncated;

   ---------------------------------------------------------------
   --  CFDP 1-byte Entity ID Test
   ---------------------------------------------------------------
   procedure Test_CFDP_1_Byte_Entities is
      H : constant CFDP.CFDP_PDU_Header :=
        (Version         => CFDP.Current_CFDP_Version,
         PDU_Kind        => CFDP.File_Directive,
         Dir             => CFDP.Toward_Receiver,
         Trans_Mode      => CFDP.Acknowledged,
         CRC             => CFDP.CRC_Not_Present,
         Large_File      => CFDP.Small_File,
         Data_Field_Len  => 0,
         Seg_Control     => CFDP.Boundaries_Preserved,
         Entity_Len      => 1,
         Seg_Meta        => CFDP.Not_Present,
         Trans_Seq_Len   => 1,
         Source_Entity   => 16#AB#,
         Transaction_Seq => 16#CD#,
         Dest_Entity     => 16#EF#);
      Encoded : constant CCSDS.Byte_Array :=
        CFDP.Encode_PDU_Header (H);
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Encoded);
   begin
      TIO.Put_Line ("  CFDP 1-byte entity IDs:");
      Check_Bool ("cfdp_1b_ok", True, R.Status = CFDP.OK);
      Check_Bool ("cfdp_1b_src", True, R.Header.Source_Entity = 16#AB#);
      Check_Bool ("cfdp_1b_tsn", True, R.Header.Transaction_Seq = 16#CD#);
      Check_Bool ("cfdp_1b_dst", True, R.Header.Dest_Entity = 16#EF#);
      Check_Bool ("cfdp_1b_len", True, R.Header_Len = 7);
   end Test_CFDP_1_Byte_Entities;

   ---------------------------------------------------------------
   --  CFDP 8-byte Entity ID Test
   ---------------------------------------------------------------
   procedure Test_CFDP_8_Byte_Entities is
      H : constant CFDP.CFDP_PDU_Header :=
        (Version         => CFDP.Current_CFDP_Version,
         PDU_Kind        => CFDP.File_Data,
         Dir             => CFDP.Toward_Sender,
         Trans_Mode      => CFDP.Unacknowledged,
         CRC             => CFDP.CRC_Present,
         Large_File      => CFDP.Large_File,
         Data_Field_Len  => 512,
         Seg_Control     => CFDP.Boundaries_Not_Preserved,
         Entity_Len      => 8,
         Seg_Meta        => CFDP.Present,
         Trans_Seq_Len   => 8,
         Source_Entity   => 16#0102030405060708#,
         Transaction_Seq => 16#FFFFFFFFFFFFFFFF#,
         Dest_Entity     => 16#0807060504030201#);
      Encoded : constant CCSDS.Byte_Array :=
        CFDP.Encode_PDU_Header (H);
      R : constant CFDP.CFDP_Decode_Result :=
        CFDP.Decode_PDU_Header (Encoded);
   begin
      TIO.Put_Line ("  CFDP 8-byte entity IDs:");
      Check_Bool ("cfdp_8b_ok", True, R.Status = CFDP.OK);
      Check_Bool ("cfdp_8b_src", True,
                  R.Header.Source_Entity = 16#0102030405060708#);
      Check_Bool ("cfdp_8b_tsn", True,
                  R.Header.Transaction_Seq = 16#FFFFFFFFFFFFFFFF#);
      Check_Bool ("cfdp_8b_dst", True,
                  R.Header.Dest_Entity = 16#0807060504030201#);
      Check_Bool ("cfdp_8b_len", True, R.Header_Len = 28);
   end Test_CFDP_8_Byte_Entities;

begin
   TIO.Put_Line ("CCSDS Stretch Goal Tests");
   TIO.Put_Line ("========================");

   Test_AOS_Encode_Decode;
   Test_AOS_Extract;
   Test_AOS_Invalid_Version;
   Test_AOS_Reserved_Spare;
   Test_Encap_Encode_Decode;
   Test_Encap_Is_Encap;
   Test_Encap_Invalid_Version;
   Test_Encap_Reserved_LOL;
   Test_Encap_Reserved_LOL_110_111;
   Test_Encap_LOL_Roundtrips;
   Test_AOS_Boundary_Values;
   Test_CFDP_Encode_Decode;
   Test_CFDP_Large_Entities;
   Test_CFDP_Invalid_Version;
   Test_CFDP_Is_PDU;
   Test_CFDP_Truncated;
   Test_CFDP_1_Byte_Entities;
   Test_CFDP_8_Byte_Entities;
   Test_SLE_Types;

   TIO.Put_Line ("========================");
   TIO.Put_Line (Passes'Image & " passed," & Fails'Image & " failed");

   if Fails > 0 then
      TIO.Put_Line ("SOME TESTS FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else
      TIO.Put_Line ("ALL TESTS PASSED");
   end if;
end Test_Stretch;
