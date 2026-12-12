--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  ADS-B / TIS-B position message field decode (BDS 0,5).
--  TC9..18: barometric altitude (Q-bit or Gillham).
--  TC20..22: GNSS height (12-bit metres); the TIS-B "fine" format
--  carried by DF18 CF=2 uses these type codes.
--  TC5..8: surface position fields (movement/track live in
--  ADSB_Spot.Surface; this package exposes the shared CPR fields).
--  The CPR pair is global-decoded by ADSB_Spot.CPR.

pragma SPARK_Mode (On);

with ADSB_Spot.Altitude;
with Spark_Bits;

package ADSB_Spot.Position is

   type Position_Source is
     (None, Barometric, Geometric, Surface);

   type Position_Result is record
      Ok          : Boolean := False;
      Source      : Position_Source := None;
      Altitude    : ADSB_Spot.Altitude.Alt_Result;
      SS          : Natural range 0 .. 3 := 0;
      --  ADS-B v0: single antenna flag; v1/v2: NIC supplement-B.
      SAF_Or_NIC_B : Boolean := False;
      Time_Sync   : Boolean := False;
      Odd         : Boolean := False;
      Lat_CPR     : Natural range 0 .. 131_071 := 0;
      Lon_CPR     : Natural range 0 .. 131_071 := 0;
      Has_CPR     : Boolean := False;
   end record;

   --  ME is the 56-bit ADS-B message field (7 bytes). TC0 (no
   --  position information), reserved type codes, and short ME arrays
   --  fail closed.
   procedure Decode
     (ME     : Spark_Bits.Byte_Array;
      Result : out Position_Result)
   with
     Pre => ME'Length = 7;

end ADSB_Spot.Position;
