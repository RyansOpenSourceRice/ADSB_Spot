--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Surface position vectors. Movement table rescaled from the ADS-B v2
--  (DO-260B) piecewise-linear encoding; the CPR pair is the real
--  DF18 BDS 0,6 pair from the jet1090 long_flight corpus
--  (ICAO 3A23FF at LFBO), with pyModeS's reference answer.

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot; use ADSB_Spot;
with ADSB_Spot.CPR;
with ADSB_Spot.Surface;
with Adsbspot_Tests.Hex;
with Spark_Bits; use Spark_Bits;

package body Adsbspot_Tests.Surface_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Movement_Table (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Movement_Reserved (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Surface_Frame (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Surface_CPR (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Surface");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Movement_Table'Access, "movement speed table");
      Registration.Register_Routine
        (T, Test_Movement_Reserved'Access, "reserved movement fails closed");
      Registration.Register_Routine
        (T, Test_Surface_Frame'Access, "surface ME fields");
      Registration.Register_Routine
        (T, Test_Surface_CPR'Access, "surface CPR pair at LFBO");
   end Register_Tests;

   procedure Check_Movement
     (Frame : String;
      Want  : Long_Float;
      Available : Boolean)
   is
      Bytes : constant Byte_Array := Hex.To_Bytes (Frame);
      R     : ADSB_Spot.Surface.Surface_Result;
   begin
      Assert (Bytes'Length = 14, "14-byte frame");
      ADSB_Spot.Surface.Decode (Bytes (5 .. 11), R);
      Assert (R.Ok, "surface decode ok");
      Assert (R.Speed_Available = Available, "speed availability");
      if Available then
         Assert (abs (R.Speed_Kt - Want) < 0.01, "movement speed");
      end if;
   end Check_Movement;

   procedure Test_Movement_Table (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Movement codes 0, 1, 9, 24, 25, 39, 94, 109, 124.
      Check_Movement ("8c3944f8400002acb23cda192b95", 0.0, False);
      Check_Movement ("903a33ff40100858d34ff3cce976", 0.0, True);
      Check_Movement ("8c394c0f389b1667e947db7bb8bc", 1.0, True);
      Check_Movement ("8c3461cf398d60597b4ea434c4d7", 7.5, True);
      Check_Movement ("8c3461cf399d6059814ea81483a9", 8.0, True);
      Check_Movement ("8c3461cf3a7f3059c94e5bf4e169", 15.0, True);
      Check_Movement ("8c3950cf3dede47bac304d3b5122", 70.0, True);
      Check_Movement ("8c3933203edde47b9e2ffa5e77b8", 100.0, True);
      Check_Movement ("8d3933203fcde2a84e39e1c6c5bc", 175.0, True);
   end Test_Movement_Table;

   procedure Test_Movement_Reserved (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Surface.Movement_Result;
   begin
      ADSB_Spot.Surface.Decode_Movement (0, R);
      Assert (R.Ok and not R.Available, "0 is no information");
      ADSB_Spot.Surface.Decode_Movement (125, R);
      Assert (not R.Ok, "125 reserved");
      ADSB_Spot.Surface.Decode_Movement (126, R);
      Assert (not R.Ok, "126 reserved");
      ADSB_Spot.Surface.Decode_Movement (127, R);
      Assert (not R.Ok, "127 reserved");
   end Test_Movement_Reserved;

   procedure Test_Surface_Frame (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Bytes : constant Byte_Array :=
        Hex.To_Bytes ("903a23ff426a4e65f7487a775d17");
      R : ADSB_Spot.Surface.Surface_Result;
   begin
      ADSB_Spot.Surface.Decode (Bytes (5 .. 11), R);
      Assert (R.Ok, "surface decode ok");
      Assert (R.TC in 5 .. 8, "TC 5..8");
      Assert (R.Has_CPR, "CPR present");
      if R.Track_Valid then
         Assert (R.Track_Deg >= 0.0 and then R.Track_Deg < 360.0,
                 "track range");
      end if;
   end Test_Surface_Frame;

   procedure Test_Surface_CPR (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Even_Bytes : constant Byte_Array :=
        Hex.To_Bytes ("903a23ff426a38565950432ebf95");
      Odd_Bytes  : constant Byte_Array :=
        Hex.To_Bytes ("903a23ff426a4e65f7487a775d17");
      ER, Odd_R : ADSB_Spot.Surface.Surface_Result;
      E, O : ADSB_Spot.CPR.CPR_Frame;
      Pos  : ADSB_Spot.CPR.Position;
   begin
      ADSB_Spot.Surface.Decode (Even_Bytes (5 .. 11), ER);
      ADSB_Spot.Surface.Decode (Odd_Bytes (5 .. 11), Odd_R);
      Assert (ER.Ok and Odd_R.Ok, "surface pair decoded");
      E := (Lat_CPR => CPR_Value (ER.Lat_CPR),
            Lon_CPR => CPR_Value (ER.Lon_CPR),
            Odd     => ER.Odd);
      O := (Lat_CPR => CPR_Value (Odd_R.Lat_CPR),
            Lon_CPR => CPR_Value (Odd_R.Lon_CPR),
            Odd     => Odd_R.Odd);
      Assert (not E.Odd and O.Odd, "even/odd flags");

      --  Reference LFBO (43.63 N, 1.37 E); odd frame is newest.
      ADSB_Spot.CPR.Decode_Surface_Global (E, O, O, 43.63, 1.37, Pos);
      Assert (Pos.Ok, "surface global decode ok");
      Assert (abs (Pos.Lat - 43.62646) < 0.001, "surface lat");
      Assert (abs (Pos.Lon - 1.37476) < 0.001, "surface lon");

      --  Even-newest branch must also stay inside the airport.
      ADSB_Spot.CPR.Decode_Surface_Global (E, O, E, 43.63, 1.37, Pos);
      Assert (Pos.Ok, "surface even-newest ok");
      Assert (abs (Pos.Lat - 43.63) < 0.1, "even lat near reference");
      Assert (abs (Pos.Lon - 1.37) < 0.1, "even lon near reference");
   end Test_Surface_CPR;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Surface_Suite;
