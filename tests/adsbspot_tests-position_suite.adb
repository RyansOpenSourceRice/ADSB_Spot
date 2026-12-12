--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Airborne position / TIS-B position vectors. The GNSS case is a
--  synthetic TC20 payload with a recomputed DF18 squitter parity;
--  the barometric case is the Riddle Ch. 5 reference frame.

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with Interfaces; use Interfaces;
with ADSB_Spot; use ADSB_Spot;
with ADSB_Spot.Decoder;
with ADSB_Spot.Position;
with Adsbspot_Tests.Hex;
with Spark_Bits; use Spark_Bits;
with Spark_Bits.CRC_Mode_S;

package body Adsbspot_Tests.Position_Suite is

   use type ADSB_Spot.Position.Position_Source;

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Baro_Position (T : in out Test_Cases.Test_Case'Class);
   procedure Test_GNSS_Position (T : in out Test_Cases.Test_Case'Class);
   procedure Test_TISB_Fine (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Surface_Position (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Position");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Baro_Position'Access, "barometric position");
      Registration.Register_Routine
        (T, Test_GNSS_Position'Access, "TC20 GNSS height");
      Registration.Register_Routine
        (T, Test_TISB_Fine'Access, "TIS-B fine DF18 CF=2");
      Registration.Register_Routine
        (T, Test_Surface_Position'Access, "surface position CPR fields");
   end Register_Tests;

   function Pack_ME
     (TC   : Unsigned_64;
      SS   : Unsigned_64;
      SAF  : Unsigned_64;
      ALT  : Unsigned_64;
      T    : Unsigned_64;
      F    : Unsigned_64;
      LAT  : Unsigned_64;
      LON  : Unsigned_64) return Byte_Array
   is
      V : Unsigned_64 :=
        (TC and 16#1F#) * 2**51
        + (SS and 16#03#) * 2**49
        + (SAF and 16#01#) * 2**48
        + (ALT and 16#0FFF#) * 2**36
        + (T and 16#01#) * 2**35
        + (F and 16#01#) * 2**34
        + (LAT and 16#1FFFF#) * 2**17
        + (LON and 16#1FFFF#);
      R : Byte_Array (1 .. 7);
   begin
      for I in 1 .. 7 loop
         R (I) := Unsigned_8 (Shift_Right (V, (7 - I) * 8) and 16#FF#);
      end loop;
      return R;
   end Pack_ME;

   procedure Put_CRC (Frame : in out Byte_Array) is
      C : constant Spark_Bits.CRC_Mode_S.CRC_Value :=
        Spark_Bits.CRC_Mode_S.Calculate (Frame (1 .. 11));
      V : constant Unsigned_32 := Unsigned_32 (C);
   begin
      Frame (12) := Unsigned_8 (Shift_Right (V, 16) and 16#FF#);
      Frame (13) := Unsigned_8 (Shift_Right (V, 8) and 16#FF#);
      Frame (14) := Unsigned_8 (V and 16#FF#);
   end Put_CRC;

   procedure Test_Baro_Position (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : constant Byte_Array :=
        Hex.To_Bytes ("8D40621D58C382D690C8AC2863A7");
      R : ADSB_Spot.Position.Position_Result;
   begin
      ADSB_Spot.Position.Decode (Frame (5 .. 11), R);
      Assert (R.Ok, "position decode ok");
      Assert (R.Source = ADSB_Spot.Position.Barometric, "barometric");
      Assert (R.Has_CPR, "CPR present");
      Assert (R.Altitude.Ok, "altitude ok");
      Assert (R.Altitude.Alt_Ft = 38_000, "38000 ft");
      Assert (not R.Odd, "even frame");
   end Test_Baro_Position;

   procedure Test_GNSS_Position (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      ME : constant Byte_Array :=
        Pack_ME (TC => 20, SS => 0, SAF => 0, ALT => 1000,
                 T => 0, F => 1, LAT => 16#10000#, LON => 16#08000#);
      R : ADSB_Spot.Position.Position_Result;
   begin
      ADSB_Spot.Position.Decode (ME, R);
      Assert (R.Ok, "GNSS position ok");
      Assert (R.Source = ADSB_Spot.Position.Geometric, "geometric");
      Assert (R.Altitude.Ok, "GNSS height ok");
      Assert (R.Altitude.Alt_M = 1000, "1000 m");
      Assert (R.Altitude.Alt_Ft = 3281, "3281 ft");
      Assert (R.Odd, "odd flag");
      Assert (R.Lat_CPR = 16#10000#, "lat copied");
      Assert (R.Lon_CPR = 16#08000#, "lon copied");
   end Test_GNSS_Position;

   procedure Test_TISB_Fine (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      ME : constant Byte_Array :=
        Pack_ME (TC => 20, SS => 0, SAF => 0, ALT => 500,
                 T => 0, F => 0, LAT => 16#04000#, LON => 16#02000#);
      Frame : Byte_Array :=
        [1 => 16#92#, 2 => 16#40#, 3 => 16#6B#, 4 => 16#90#,
         5 => ME (1), 6 => ME (2), 7 => ME (3), 8 => ME (4),
         9 => ME (5), 10 => ME (6), 11 => ME (7),
         12 => 0, 13 => 0, 14 => 0];
      Info : ADSB_Spot.Decoder.Frame_Info;
      R    : ADSB_Spot.Position.Position_Result;
   begin
      Put_CRC (Frame);
      ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
      Assert (Info.DF = DF_18, "DF18");
      Assert (Info.Has_CF and then Info.CF = 2, "CF=2");
      Assert (ADSB_Spot.Decoder.Is_TISB_Fine (Info), "TIS-B fine");
      Assert (Info.Ok, "squitter CRC ok");
      Assert (Info.Has_ME_Data, "ME exposed");
      ADSB_Spot.Position.Decode (Info.ME_Data, R);
      Assert (R.Ok and then R.Source = ADSB_Spot.Position.Geometric,
              "TIS-B GNSS position");
      Assert (R.Altitude.Alt_M = 500, "500 m");
   end Test_TISB_Fine;

   procedure Test_Surface_Position (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Frame : constant Byte_Array :=
        Hex.To_Bytes ("903a23ff426a4e65f7487a775d17");
      R : ADSB_Spot.Position.Position_Result;
   begin
      ADSB_Spot.Position.Decode (Frame (5 .. 11), R);
      Assert (R.Ok, "surface position ok");
      Assert (R.Source = ADSB_Spot.Position.Surface, "surface source");
      Assert (R.Has_CPR, "CPR present");
      Assert (not R.Altitude.Ok, "no altitude on surface");
   end Test_Surface_Position;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Position_Suite;
