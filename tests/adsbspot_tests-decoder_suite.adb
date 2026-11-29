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
with Interfaces;
with Spark_Bits; use Spark_Bits;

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
   end Register_Tests;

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

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Decoder_Suite;
