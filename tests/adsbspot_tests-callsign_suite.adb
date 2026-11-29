--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot.Callsign;

package body Adsbspot_Tests.Callsign_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_KLM (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Riddle_KLM1023 (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Zero_Rejected (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Bad_Sextet (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Callsign");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_KLM'Access, "KLM123 decode");
      Registration.Register_Routine
        (T, Test_Riddle_KLM1023'Access, "Riddle Ch. 4 KLM1023");
      Registration.Register_Routine
        (T, Test_Zero_Rejected'Access, "0 sextet rejected");
      Registration.Register_Routine
        (T, Test_Bad_Sextet'Access, "bad sextet fails whole callsign");
   end Register_Tests;

   procedure Test_KLM (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : ADSB_Spot.Callsign.Sextet_Array (0 .. 7) := [11, 12, 13, 49, 50, 51, 32, 32];
      R : ADSB_Spot.Callsign.Callsign_Result;
   begin
      ADSB_Spot.Callsign.Decode (V, R);
      Assert (R.Ok, "decode ok");
      Assert (R.Text = "KLM123  ", "KLM123 + padding");
   end Test_KLM;

   procedure Test_Riddle_KLM1023 (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Riddle Ch. 4 example: 8D4840D6202CC371C32CE0576098, ME sextets
      --  001011 001100 001101 110001 110000 110010 110011 100000.
      V : ADSB_Spot.Callsign.Sextet_Array (0 .. 7) :=
        [11, 12, 13, 49, 48, 50, 51, 32];
      R : ADSB_Spot.Callsign.Callsign_Result;
   begin
      ADSB_Spot.Callsign.Decode (V, R);
      Assert (R.Ok, "decode ok");
      Assert (R.Text = "KLM1023 ", "KLM1023 + space");
   end Test_Riddle_KLM1023;

   procedure Test_Zero_Rejected (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  0 maps to '#' (unused) in the Riddle Ch. 4 table: rejected.
      V : ADSB_Spot.Callsign.Sextet_Array (0 .. 7) :=
        [11, 12, 13, 0, 50, 51, 32, 32];
      R : ADSB_Spot.Callsign.Callsign_Result;
   begin
      ADSB_Spot.Callsign.Decode (V, R);
      Assert (not R.Ok, "0 sextet fails");
   end Test_Zero_Rejected;

   procedure Test_Bad_Sextet (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      V : ADSB_Spot.Callsign.Sextet_Array (0 .. 7) := [11, 12, 13, 63, 50, 51, 32, 32];
      R : ADSB_Spot.Callsign.Callsign_Result;
   begin
      ADSB_Spot.Callsign.Decode (V, R);
      Assert (not R.Ok, "bad sextet fails");
      Assert (R.Text = "        ", "output blanked");
   end Test_Bad_Sextet;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Callsign_Suite;
