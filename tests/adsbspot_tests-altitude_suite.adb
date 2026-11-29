--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot.Altitude;

package body Adsbspot_Tests.Altitude_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Qbit_38k (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Gillham_Unsupported (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AC13_Roundtrip (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Altitude");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Qbit_38k'Access, "Q-bit 38000 ft");
      Registration.Register_Routine
        (T, Test_Gillham_Unsupported'Access, "Gillham fails closed");
      Registration.Register_Routine
        (T, Test_AC13_Roundtrip'Access, "AC13 round trip");
   end Register_Tests;

   procedure Test_Qbit_38k (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      ADSB_Spot.Altitude.Decode_Qbit (1560, R);
      Assert (R.Ok and R.Supported, "ok + supported");
      Assert (R.Alt_Ft = 38_000, "38000 ft");
   end Test_Qbit_38k;

   procedure Test_Gillham_Unsupported (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      ADSB_Spot.Altitude.Decode_AC_13 (16#0000#, R);
      Assert (not R.Supported, "Gillham unsupported");
      Assert (not R.Ok, "no guessed altitude");
   end Test_Gillham_Unsupported;

   procedure Test_AC13_Roundtrip (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
      --  N=1560 -> Hi=97, Lo=8 -> AC13 = 97*32 + 16 + 8 = 3128.
   begin
      ADSB_Spot.Altitude.Decode_AC_13 (3128, R);
      Assert (R.Ok and R.Supported, "ok + supported");
      Assert (R.Alt_Ft = 38_000, "38000 ft round trip");
   end Test_AC13_Roundtrip;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Altitude_Suite;
