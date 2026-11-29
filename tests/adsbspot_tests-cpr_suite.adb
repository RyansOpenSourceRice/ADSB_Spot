--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  CPR global decode against the Riddle Ch. 5 reference pair:
--  even 8D40621D58C382D690C8AC2863A7 / odd 8D40621D58C386435CC412692AD6
--  Book answers: even-latest (52.25720214843750, 3.91937255859375),
--  odd-latest (52.26578017412606, 3.938912527901786).

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with Interfaces; use Interfaces;
with ADSB_Spot; use ADSB_Spot;
with ADSB_Spot.CPR;
with Adsbspot_Tests.Hex;
with Spark_Bits; use Spark_Bits;
with Spark_Bits.Cursor;

package body Adsbspot_Tests.CPR_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Extract_CPR
     (Frame : Byte_Array;
      CPR   : out ADSB_Spot.CPR.CPR_Frame;
      Ok    : out Boolean);

   procedure Test_Global_Pair (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Zone_Mismatch (T : in out Test_Cases.Test_Case'Class);
   procedure Test_NL_Table (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("CPR");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Global_Pair'Access, "global decode reference pair");
      Registration.Register_Routine
        (T, Test_Zone_Mismatch'Access, "zone mismatch fails closed");
      Registration.Register_Routine
        (T, Test_NL_Table'Access, "NL branch table");
   end Register_Tests;

   --  ME layout (frame bits): DF(5) CA(3) ICAO(24) | TC(5) SS(2) SAF(1)
   --  ALT(12) T(1) F(1) LAT(17) LON(17) | PI(24).
   --  F = frame bit 54, LAT = bits 55..71, LON = bits 72..88 (1-based).
   procedure Extract_CPR
     (Frame : Byte_Array;
      CPR   : out ADSB_Spot.CPR.CPR_Frame;
      Ok    : out Boolean)
   is
      Cur : Spark_Bits.Cursor.Cursor := Spark_Bits.Cursor.First (Frame'Length);
      V, F, La, Lo : Unsigned_32;
      E : Error_Kind;
   begin
      CPR := (others => <>);
      Ok := False;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 32, V, E);
      if E /= None then return; end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 21, V, E);
      if E /= None then return; end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 1, F, E);
      if E /= None then return; end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 17, La, E);
      if E /= None then return; end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 17, Lo, E);
      if E /= None then return; end if;
      CPR := (Lat_CPR => CPR_Value (La),
              Lon_CPR => CPR_Value (Lo),
              Odd     => (F = 1));
      Ok := True;
   end Extract_CPR;

   procedure Test_Global_Pair (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Even_F : Byte_Array :=
        Hex.To_Bytes ("8D40621D58C382D690C8AC2863A7");
      Odd_F : Byte_Array :=
        Hex.To_Bytes ("8D40621D58C386435CC412692AD6");
      E, O : ADSB_Spot.CPR.CPR_Frame;
      Ok_E, Ok_O : Boolean;
      Pos : ADSB_Spot.CPR.Position;
   begin
      Extract_CPR (Even_F, E, Ok_E);
      Extract_CPR (Odd_F, O, Ok_O);
      Assert (Ok_E and Ok_O, "CPR fields extracted");
      Assert (not E.Odd, "even frame F=0");
      Assert (O.Odd, "odd frame F=1");
      ADSB_Spot.CPR.Decode_Global (E, O, E, Pos);
      Assert (Pos.Ok, "global decode ok (even latest)");
      Assert (abs (Pos.Lat - 52.25720214843750) < 0.001, "lat book value");
      Assert (abs (Pos.Lon - 3.91937255859375) < 0.001, "lon book value");
      ADSB_Spot.CPR.Decode_Global (E, O, O, Pos);
      Assert (Pos.Ok, "global decode ok (odd latest)");
      Assert (abs (Pos.Lat - 52.26578017412606) < 0.001, "odd lat");
      Assert (abs (Pos.Lon - 3.938912527901786) < 0.001, "odd lon");
   end Test_Global_Pair;

   procedure Test_Zone_Mismatch (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  rlat0 ~ 65.34 (NL 24) vs rlat1 ~ 65.29 (NL 25): different
      --  longitude zones, so the pair must fail closed. Margins to the
      --  nearest NL boundary and to the next j integer both exceed 0.02,
      --  so float rounding cannot flip the outcome.
      E : ADSB_Spot.CPR.CPR_Frame :=
        (Lat_CPR => 116_654, Lon_CPR => 20_000, Odd => False);
      O : ADSB_Spot.CPR.CPR_Frame :=
        (Lat_CPR => 91_881, Lon_CPR => 20_000, Odd => True);
      Pos : ADSB_Spot.CPR.Position;
   begin
      ADSB_Spot.CPR.Decode_Global (E, O, O, Pos);
      Assert (not Pos.Ok, "zone mismatch fails closed");
   end Test_Zone_Mismatch;

   procedure Test_NL_Table (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (ADSB_Spot.CPR.NL (0.0) = 59, "equator 59");
      Assert (ADSB_Spot.CPR.NL (52.257) = 36, "Riddle Ch. 5: NL=36");
      Assert (ADSB_Spot.CPR.NL (87.5) = 1, "polar 1");
      Assert (ADSB_Spot.CPR.NL (-33.0) = 50, "south 50");
      Assert (ADSB_Spot.CPR.NL (35.88) = 48, "mid-lat 48");
      Assert (ADSB_Spot.CPR.NL (65.34) = 24, "high-lat 24");
   end Test_NL_Table;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.CPR_Suite;
