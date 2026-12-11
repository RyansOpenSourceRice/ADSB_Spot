--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  ADS-B surface position (TC5..8): ground movement, track, and the
--  raw CPR fields. Movement follows the ADS-B v2 piecewise-linear
--  table (DO-260B): code 1 is stopped, codes 2..124 are speed bins,
--  codes 0 and 125..127 carry no usable speed. The CPR pair is
--  decoded by ADSB_Spot.CPR.Decode_Surface_Global.

pragma SPARK_Mode (On);

with Spark_Bits;

package ADSB_Spot.Surface is

   type Movement_Result is record
      Ok        : Boolean := False;
      Available : Boolean := False;
      Speed_Kt  : Long_Float := 0.0;
   end record;

   --  Decode one 7-bit MOV field. Code 0 is a valid "no information"
   --  report (Ok=True, Available=False); codes 125..127 are reserved
   --  and fail closed.
   procedure Decode_Movement
     (Movement : Natural;
      Result   : out Movement_Result)
   with
     Pre => Movement <= 127;

   type Surface_Result is record
      Ok              : Boolean := False;
      TC              : Natural range 0 .. 31 := 0;
      Movement        : Natural range 0 .. 127 := 0;
      Speed_Available : Boolean := False;
      Speed_Kt        : Long_Float := 0.0;
      Track_Valid     : Boolean := False;
      Track_Deg       : Long_Float := 0.0;
      Time_Sync       : Boolean := False;
      Odd             : Boolean := False;
      Lat_CPR         : Natural range 0 .. 131_071 := 0;
      Lon_CPR         : Natural range 0 .. 131_071 := 0;
      Has_CPR         : Boolean := False;
   end record;

   --  ME is the 56-bit ADS-B message field (7 bytes), as extracted
   --  from a DF17/DF18 frame. Non-surface type codes fail closed.
   procedure Decode
     (ME     : Spark_Bits.Byte_Array;
      Result : out Surface_Result)
   with
     Pre => ME'Length = 7;

end ADSB_Spot.Surface;
