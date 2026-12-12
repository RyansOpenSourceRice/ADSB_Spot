--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Barometric and geometric altitude:
--    * Q=1 AC13/AC12: 25 ft linear encoding.
--    * Q=0 AC13/AC12: Gillham (Mode C) 100 ft reflected-Gray encoding.
--    * GNSS height (TC20..22): plain 12-bit metres.
--  Fail-closed: metric (M=1) AC13, invalid Gillham codes, and the
--  all-zero "altitude unavailable" code return Ok := False; a Gillham
--  number is never returned as if it were Q=1 linear.

pragma SPARK_Mode (On);


package ADSB_Spot.Altitude is

   type Altitude_Source is (Barometric, Geometric);

   type Alt_Result is record
      Ok        : Boolean := False;
      Supported : Boolean := False;
      Source    : Altitude_Source := Barometric;
      Alt_Ft    : Integer := 0;
      --  Meaningful only for Geometric (GNSS height) results.
      Alt_M     : Integer := 0;
   end record;

   --  AC13 is the 13-bit Mode S altitude code (DF0/4/16/20/21).
   procedure Decode_AC_13
     (AC13   : Unsigned_32;
      Result : out Alt_Result)
   with
     Pre => AC13 <= 8191;

   --  AC12 is the 12-bit ADS-B airborne-position altitude field
   --  (TC9..18 barometric, Q-bit present; M bit removed).
   procedure Decode_AC_12
     (AC12   : Unsigned_32;
      Result : out Alt_Result)
   with
     Pre => AC12 <= 4095;

   --  Q=1 25 ft linear decode on the 11-bit N value.
   procedure Decode_Qbit
     (N      : Natural;
      Result : out Alt_Result)
   with
     Pre => N <= 2047;

   --  GNSS height (TC20..22): the 12-bit field is an unsigned integer
   --  number of metres above the ellipsoid. Zero means "unavailable".
   procedure Decode_GNSS_Height
     (Meters : Natural;
      Result : out Alt_Result)
   with
     Pre => Meters <= 4095;

end ADSB_Spot.Altitude;
