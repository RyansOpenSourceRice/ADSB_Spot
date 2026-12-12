--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Compact Position Reporting (CPR) global decode, airborne (NZ=15).
--  Per ICAO 9871: one even + one odd frame. NL via branch table
--  (no trig imports in the proof closure). Fail-closed.

pragma SPARK_Mode (On);

package ADSB_Spot.CPR is

   NZ_Airborne : constant := 15;

   type CPR_Frame is record
      Lat_CPR : CPR_Value := 0;
      Lon_CPR : CPR_Value := 0;
      Odd     : Boolean := False;
   end record;

   type Position is record
      Ok  : Boolean := False;
      Lat : Long_Float := 0.0;
      Lon : Long_Float := 0.0;
   end record;

   --  Longitude zone count: NL ranges over 1 .. 59 by construction.
   --  Carrying the range in the type (not just a postcondition) keeps
   --  the int-to-float conversions downstream provable at Silver.
   subtype Zone_Count is Natural range 1 .. 59;

   function NL (Lat : Long_Float) return Zone_Count
   with
     Pre => Lat >= -90.0 and then Lat <= 90.0;

   procedure Decode_Global
     (Even   : CPR_Frame;
      Odd    : CPR_Frame;
      Latest : CPR_Frame;
      Pos    : out Position)
   with
     Pre => (not Even.Odd and then Odd.Odd);

   --  Surface global decode (NZ=19, 90-degree latitude cells). Surface
   --  CPR is quadrant-ambiguous, so the caller supplies a reference
   --  position (normally the receiver location). The nearest valid
   --  quadrant is selected; a pair whose resolved latitudes fall in
   --  different NL zones fails closed, as does a result outside
   --  latitude -90..90 or longitude -180..180.
   procedure Decode_Surface_Global
     (Even    : CPR_Frame;
      Odd     : CPR_Frame;
      Latest  : CPR_Frame;
      Ref_Lat : Long_Float;
      Ref_Lon : Long_Float;
      Pos     : out Position)
   with
     Pre => (not Even.Odd and then Odd.Odd)
       and then Ref_Lat >= -90.0 and then Ref_Lat <= 90.0
       and then Ref_Lon >= -180.0 and then Ref_Lon <= 180.0;

end ADSB_Spot.CPR;
