--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Decoder vectors.
--  DF17 pair (ME content matches the well-known dump1090 CPR example;
--  parity bytes are valid CRC-24/Mode S data-vs-PI encodings):
--  Even: 8D40621D58C382D690C8AC2863A7
--  Odd : 8D40621D58C386435CC412692AD6
--  Both are DF17 / ICAO 40621D / TC 11.
--  DF20 addressed vector (synthetic, valid AP = CRC xor AA):
--  A0000C3800000000000000ED70D4 (ICAO 40621D, AC13 -> 38000 ft).

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot; use ADSB_Spot;
with ADSB_Spot.Decoder;
with Adsbspot_Tests.Hex;
with Interfaces; use Interfaces;
with Spark_Bits; use Spark_Bits;
with Spark_Bits.CRC_Mode_S;

package body Adsbspot_Tests.Decoder_Suite is

   use type Interfaces.Unsigned_32;

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_DF17_Even (T : in out Test_Cases.Test_Case'Class);
   procedure Test_DF17_Odd (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Real_Frames (T : in out Test_Cases.Test_Case'Class);
   procedure Test_DF18_Dispatch (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Short_Frame (T : in out Test_Cases.Test_Case'Class);
   procedure Test_DF20_Addressed (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Comm_B_Payload (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Comm_D_Payload (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Decoder");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_DF17_Even'Access, "DF17 even full decode");
      Registration.Register_Routine
        (T, Test_DF17_Odd'Access, "DF17 odd full decode");
      Registration.Register_Routine
        (T, Test_Real_Frames'Access, "Riddle velocity + callsign frames");
      Registration.Register_Routine
        (T, Test_DF18_Dispatch'Access, "DF18 dispatch + TC");
      Registration.Register_Routine
        (T, Test_Short_Frame'Access, "DF11 short dispatch");
      Registration.Register_Routine
        (T, Test_DF20_Addressed'Access, "DF20 addressed CRC");
      Registration.Register_Routine
        (T, Test_Comm_B_Payload'Access, "DF20 Comm-B MB payload");
      Registration.Register_Routine
        (T, Test_Comm_D_Payload'Access, "DF24..31 Comm-D fields");
   end Register_Tests;

   procedure Put_Addressed_CRC
     (Frame   : in out Byte_Array;
      Address : ICAO_Address)
   is
      C : constant Spark_Bits.CRC_Mode_S.CRC_Value :=
        Spark_Bits.CRC_Mode_S.Calculate (Frame (1 .. 11));
      V : constant Unsigned_32 :=
        Unsigned_32 (C) xor Unsigned_32 (Address);
   begin
      Frame (12) := Unsigned_8 (Shift_Right (V, 16) and 16#FF#);
      Frame (13) := Unsigned_8 (Shift_Right (V, 8) and 16#FF#);
      Frame (14) := Unsigned_8 (V and 16#FF#);
   end Put_Addressed_CRC;

   procedure Test_DF17_Even (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : Byte_Array :=
        Hex.To_Bytes ("8D40621D58C382D690C8AC2863A7");
      Info : ADSB_Spot.Decoder.Frame_Info;
   begin
      Assert (Frame'Length = 14, "14-byte frame");
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_17, "DF17");
      Assert (Info.DF_Raw = 17, "raw 17");
      Assert (Info.Has_ICAO, "has ICAO");
      Assert (Info.ICAO = 16#40621D#, "ICAO 40621D");
      Assert (Info.Has_TC, "has TC");
      Assert (Info.TC = 11, "TC 11 airborne position");
      Assert (Info.CRC_Squitter_Ok, "CRC data-vs-PI ok");
      Assert (Info.Ok, "frame ok");
   end Test_DF17_Even;

   procedure Test_DF17_Odd (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : Byte_Array :=
        Hex.To_Bytes ("8D40621D58C386435CC412692AD6");
      Info : ADSB_Spot.Decoder.Frame_Info;
   begin
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_17, "DF17");
      Assert (Info.ICAO = 16#40621D#, "ICAO 40621D");
      Assert (Info.TC = 11, "TC 11");
      Assert (Info.CRC_Squitter_Ok, "CRC data-vs-PI ok");
      Assert (Info.Ok, "frame ok");
   end Test_DF17_Odd;

   procedure Test_Real_Frames (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Vel : Byte_Array :=
        Hex.To_Bytes ("8D485020994409940838175B284F");
      Call : Byte_Array :=
        Hex.To_Bytes ("8D4840D6202CC371C32CE0576098");
      Info : ADSB_Spot.Decoder.Frame_Info;
   begin
      ADSB_Spot.Decoder.Decode_Frame (Vel, Info);
      Assert (Info.Ok, "velocity frame ok");
      Assert (Info.DF = DF_17, "DF17");
      Assert (Info.TC = 19, "TC19 velocity");
      ADSB_Spot.Decoder.Decode_Frame (Call, Info);
      Assert (Info.Ok, "callsign frame ok");
      Assert (Info.DF = DF_17, "DF17");
      Assert (Info.TC = 4, "TC4 identification");
      Assert (Info.ICAO = 16#4840D6#, "ICAO 4840D6");
   end Test_Real_Frames;

   procedure Test_DF18_Dispatch (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  DF18 dispatch check via first-byte swap only (CRC not asserted;
      --  re-encoding the parity for a synthetic DF18 is out of scope).
      Frame : Byte_Array :=
        Hex.To_Bytes ("9240621D58C382D690C8AC2863A7");
      DF : Downlink_Format;
      Raw : Natural;
      Ok : Boolean;
   begin
      Frame (1) := 16#92#;
      ADSB_Spot.Decoder.Get_DF (Frame, DF, Raw, Ok);
      Assert (Ok, "DF read ok");
      Assert (DF = DF_18, "DF18");
      Assert (Raw = 18, "raw 18");
   end Test_DF18_Dispatch;

   procedure Test_DF20_Addressed (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : Byte_Array :=
        Hex.To_Bytes ("A0000C3800000000000000ED70D4");
      Info : ADSB_Spot.Decoder.Frame_Info;
      Ok_Ad, Ok_Wrong : Boolean;
   begin
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_20, "DF20");
      --  Addressed replies carry no address in the clear.
      Assert (not Info.Has_ICAO, "no clear-text ICAO on DF20");
      Assert (not Info.Ok, "Decode_Frame alone cannot auth addressed");
      --  Authentication needs the expected address from the caller.
      ADSB_Spot.Decoder.Validate_Addressed (Frame, 16#40621D#, Ok_Ad);
      Assert (Ok_Ad, "CRC xor AA = AP");
      ADSB_Spot.Decoder.Validate_Addressed (Frame, 16#000000#, Ok_Wrong);
      Assert (not Ok_Wrong, "wrong address fails");
   end Test_DF20_Addressed;

   procedure Test_Short_Frame (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : Byte_Array := Hex.To_Bytes ("5D40621D17B1C0");
      DF : Downlink_Format;
      Raw : Natural;
      Ok : Boolean;
      ICAO : ICAO_Address;
      Ok_AA : Boolean;
   begin
      Assert (Frame'Length = 7, "7-byte short frame");
      ADSB_Spot.Decoder.Get_DF (Frame, DF, Raw, Ok);
      Assert (Ok, "DF read ok");
      Assert (DF = DF_11, "DF11 All-Call reply");
      ADSB_Spot.Decoder.Get_ICAO (Frame, ICAO, Ok_AA);
      Assert (Ok_AA, "ICAO read ok");
      Assert (ICAO = 16#40621D#, "ICAO 40621D");
   end Test_Short_Frame;

   procedure Test_Comm_B_Payload (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : constant Byte_Array :=
        Hex.To_Bytes ("A000083E202CC371C31DE0AA1CCF");
      Info : ADSB_Spot.Decoder.Frame_Info;
   begin
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_20, "DF20");
      Assert (Info.Has_MB, "MB exposed");
      Assert (Info.MB = Frame (5 .. 11), "MB bytes 33..88");
      Assert (not Info.Has_ICAO, "no clear-text address");
      Assert (not Info.Ok, "addressed reply needs caller authentication");
   end Test_Comm_B_Payload;

   procedure Test_Comm_D_Payload (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  DF24..31: first two bits are 1; 0xF5 gives raw DF 30,
      --  KE=1 (bit 4), ND=5 (bits 5..8).
      Frame : Byte_Array :=
        [1 => 16#F5#, 2 => 16#11#, 3 => 16#22#, 4 => 16#33#,
         5 => 16#44#, 6 => 16#55#, 7 => 16#66#, 8 => 16#77#,
         9 => 16#88#, 10 => 16#99#, 11 => 16#AA#,
         12 => 0, 13 => 0, 14 => 0];
      Info : ADSB_Spot.Decoder.Frame_Info;
      Ok, Wrong : Boolean;
   begin
      Put_Addressed_CRC (Frame, 16#40621D#);
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_24, "DF24 family");
      Assert (Info.DF_Raw = 30, "raw DF 30");
      Assert (Info.KE, "KE=1");
      Assert (Info.ND = 5, "ND=5");
      Assert (Info.Has_MD, "MD exposed");
      Assert (Info.MD = Frame (2 .. 11), "MD bytes 9..88");
      Assert (not Info.Has_ICAO, "no clear-text address");
      Assert (not Info.Ok, "Comm-D needs Validate_Addressed");
      ADSB_Spot.Decoder.Validate_Addressed
        (Frame, 16#40621D#, Ok);
      Assert (Ok, "AP = CRC xor AA");
      ADSB_Spot.Decoder.Validate_Addressed
        (Frame, 16#000000#, Wrong);
      Assert (not Wrong, "wrong address fails");
   end Test_Comm_D_Payload;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Decoder_Suite;
