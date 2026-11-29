--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  ICAO 6-bit callsign (TC1..4, 8 x 6 bits). Accepts A-Z (1..26),
--  0-9 (48..57), space (32) per Sun, The 1090MHz Riddle, Ch. 4.
--  Value 0 ('#' / unused) and all other sextets fail the whole callsign.
--  No partial strings.

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package ADSB_Spot.Callsign is

   subtype Sextet is Unsigned_8 range 0 .. 63;

   type Sextet_Array is array (Natural range <>) of Sextet;

   type Callsign_Result is record
      Ok   : Boolean := False;
      Text : Callsign_String := (others => ' ');
   end record;

   procedure Decode
     (Values : Sextet_Array;
      Result : out Callsign_Result)
   with
     Pre => Values'Length = 8;

end ADSB_Spot.Callsign;
