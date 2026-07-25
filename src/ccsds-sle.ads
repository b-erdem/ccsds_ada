--  Copyright (C) 2025 Baris Erdem <brserdem@proton.me>
--  SPDX-License-Identifier: Apache-2.0

--  CCSDS Space Link Extension (SLE) Service Identifiers (CCSDS 132.0-B-3).
--
--  SLE provides standard interfaces between ground stations and
--  mission control for space link data transfer. This package defines
--  the service types, delivery modes, and related identifiers.

package CCSDS.SLE is

   pragma Pure;
   pragma SPARK_Mode;

   --  SLE Service Types (CCSDS 132.0-B-3 Section 2.2)
   --
   --  Return Link Services (space-to-ground):
   --    RAF  = Return All Frames
   --    RCF  = Return Channel Frames
   --    ROCF = Return Operational Control Field
   --
   --  Forward Link Services (ground-to-space):
   --    CLTU = Communications Link Transmission Unit
   --    FSP  = Forward Space Packet
   --
   --  Offline services:
   --    ROFF = Return Offline Frame

   type Service_Type is
     (RAF,    --  Return All Frames
      RCF,    --  Return Channel Frames
      ROCF,   --  Return Operational Control Field
      CLTU,   --  Communications Link Transmission Unit
      FSP,    --  Forward Space Packet
      ROFF);  --  Return Offline Frame

   --  Service direction
   type Link_Direction is (Return_Link, Forward_Link);

   function Direction_Of (S : Service_Type) return Link_Direction is
     (case S is
         when RAF | RCF | ROCF | ROFF => Return_Link,
         when CLTU | FSP              => Forward_Link);

   --  SLE Delivery Mode (CCSDS 132.0-B-3 Section 2.3)
   type Delivery_Mode is
     (Online_Complete,   --  All frames, in order
      Online_Timely,     --  Frames delivered in real-time, may drop
      Offline);          --  Stored data retrieved later

   --  SLE Bind and Unbind operations state machine
   type Bind_State is
     (Unbound,   --  No association
      Bound,     --  Associated but not transferring
      Active);   --  Transferring data

   --  SLE Service Instance State (CCSDS 132.0-B-3 Section 3)
   type Service_Instance_State is
     (SI_Unbound,
      SI_Ready,
      SI_Active,
      SI_Peer_Abort);

   --  SLE version number
   type Version_Number is range 1 .. 5;

   Current_SLE_Version : constant Version_Number := 5;

   --  Return link frame quality
   type Frame_Quality is
     (Good,
      Erred,
      Undetermined);

   --  SLE credentials type
   type Credentials_Type is (Unused, Used);

   --  SLE Diagnostics for common operations
   type Bind_Diagnostic is
     (Access_Denied,
      Service_Type_Not_Supported,
      Version_Not_Supported,
      No_Such_Service_Instance,
      Already_Bound,
      SI_Not_Accessible_To_This_Initiator,
      Inconsistent_Service_Type,
      Invalid_Time,
      Invalid_Responder_Id,
      Other_Reason);

   type Unbind_Reason is
     (UBR_End,
      UBR_Suspend,
      UBR_Version_Not_Supported,
      UBR_Other);

   type Peer_Abort_Diagnostic is
     (PA_Access_Denied,
      PA_Unexpected_Responder_Id,
      PA_Operational_Requirement,
      PA_Protocol_Error,
      PA_Communications_Failure,
      PA_Encoding_Error,
      PA_Return_Timeout,
      PA_End_Of_Service_Provision_Period,
      PA_Unsolicited_Invoke_Id,
      PA_Other);

   --  Service Instance Identifier components
   --  SLE uses a hierarchical naming: SAGR.SPACK.service-type.SI-id

   --  Maximum length for identifier strings (stack-bounded)
   Max_Identifier_Length : constant := 64;

   subtype Identifier_Length is Natural range 0 .. Max_Identifier_Length;

   type Service_Identifier is record
      Name_Length : Identifier_Length := 0;
      Name       : String (1 .. Max_Identifier_Length) :=
        [others => ' '];
   end record;

   --  SLE Transfer Buffer size limits
   Min_Buffer_Size : constant := 1;
   Max_Buffer_Size : constant := 65535;

   type Buffer_Size is range Min_Buffer_Size .. Max_Buffer_Size;

   --  Reporting cycle (in seconds, 0 = disabled)
   type Reporting_Cycle is range 0 .. 600;

   Reporting_Disabled : constant Reporting_Cycle := 0;

   pragma Inline (Direction_Of);

end CCSDS.SLE;
