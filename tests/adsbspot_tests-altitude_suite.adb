--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot.Altitude;

package body Adsbspot_Tests.Altitude_Suite is

   use type ADSB_Spot.Altitude.Altitude_Source;

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Qbit_38k (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AC13_Qbit (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AC13_Gillham (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Gillham_Invalid (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AC12_Roundtrip (T : in out Test_Cases.Test_Case'Class);
   procedure Test_AC12_Gillham (T : in out Test_Cases.Test_Case'Class);
   procedure Test_GNSS_Height (T : in out Test_Cases.Test_Case'Class);
   procedure Test_GNSS_Zero (T : in out Test_Cases.Test_Case'Class);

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
        (T, Test_AC13_Qbit'Access, "AC13 Q=1 36000 ft");
      Registration.Register_Routine
        (T, Test_AC13_Gillham'Access, "AC13 Gillham 50000 ft");
      Registration.Register_Routine
        (T, Test_Gillham_Invalid'Access, "Gillham invalid fails closed");
      Registration.Register_Routine
        (T, Test_AC12_Roundtrip'Access, "AC12 Q=1 38000 ft");
      Registration.Register_Routine
        (T, Test_AC12_Gillham'Access, "AC12 Gillham 50000 ft");
      Registration.Register_Routine
        (T, Test_GNSS_Height'Access, "GNSS height metres to feet");
      Registration.Register_Routine
        (T, Test_GNSS_Zero'Access, "GNSS zero unavailable");
   end Register_Tests;

   procedure Test_Qbit_38k (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      ADSB_Spot.Altitude.Decode_Qbit (1560, R);
      Assert (R.Ok and R.Supported, "ok + supported");
      Assert (R.Alt_Ft = 38_000, "38000 ft");
   end Test_Qbit_38k;

   procedure Test_AC13_Qbit (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      --  Real DF4 frame 20001718029FCD: AC13 = 0x1718 (Q=1).
      ADSB_Spot.Altitude.Decode_AC_13 (16#1718#, R);
      Assert (R.Ok and R.Supported, "ok + supported");
      Assert (R.Source = ADSB_Spot.Altitude.Barometric, "barometric");
      Assert (R.Alt_Ft = 36_000, "36000 ft");
      --  N=1560 (38000 ft) inserts Q=1 at bit 4 and clears M.
      ADSB_Spot.Altitude.Decode_AC_13 (16#1838#, R);
      Assert (R.Ok and R.Alt_Ft = 38_000, "AC13 0x1838 is 38000 ft");
   end Test_AC13_Qbit;

   procedure Test_AC13_Gillham (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      --  Synthetic AC13 with M=0, Q=0; N500=102, N100=3.
      ADSB_Spot.Altitude.Decode_AC_13 (16#0623#, R);
      Assert (R.Ok and R.Supported, "Gillham ok + supported");
      Assert (R.Source = ADSB_Spot.Altitude.Barometric, "barometric");
      Assert (R.Alt_Ft = 50_000, "50000 ft");
   end Test_AC13_Gillham;

   procedure Test_Gillham_Invalid (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      --  All-zero is the unavailable code.
      ADSB_Spot.Altitude.Decode_AC_13 (16#0000#, R);
      Assert (R.Supported and not R.Ok, "zero unavailable");
      --  C1/C4 set gives a Gray 100s digit of 6, invalid.
      ADSB_Spot.Altitude.Decode_AC_13 (16#1100#, R);
      Assert (R.Supported and not R.Ok, "invalid 100s digit");
      --  M=1 selects the unsupported metric encoding.
      ADSB_Spot.Altitude.Decode_AC_13 (16#0040#, R);
      Assert (not R.Supported and not R.Ok, "metric unsupported");
   end Test_Gillham_Invalid;

   procedure Test_AC12_Roundtrip (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      --  0xC38 is the AC12 field for N=1560 (38000 ft).
      ADSB_Spot.Altitude.Decode_AC_12 (16#0C38#, R);
      Assert (R.Ok and R.Supported, "ok + supported");
      Assert (R.Alt_Ft = 38_000, "38000 ft");
   end Test_AC12_Roundtrip;

   procedure Test_AC12_Gillham (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      --  AC13 0x0623 with the M bit removed is AC12 0x323.
      ADSB_Spot.Altitude.Decode_AC_12 (16#0323#, R);
      Assert (R.Ok and R.Supported, "Gillham ok + supported");
      Assert (R.Alt_Ft = 50_000, "50000 ft");
   end Test_AC12_Gillham;

   procedure Test_GNSS_Height (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      ADSB_Spot.Altitude.Decode_GNSS_Height (1000, R);
      Assert (R.Ok and R.Supported, "gnss ok + supported");
      Assert (R.Source = ADSB_Spot.Altitude.Geometric, "geometric");
      Assert (R.Alt_M = 1000, "1000 m");
      Assert (R.Alt_Ft = 3281, "3281 ft");
   end Test_GNSS_Height;

   procedure Test_GNSS_Zero (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Altitude.Alt_Result;
   begin
      ADSB_Spot.Altitude.Decode_GNSS_Height (0, R);
      Assert (R.Supported and not R.Ok, "zero is unavailable");
      Assert (R.Source = ADSB_Spot.Altitude.Geometric, "geometric");
   end Test_GNSS_Zero;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Altitude_Suite;
