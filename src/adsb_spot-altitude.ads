--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Barometric altitude: Q-bit path only. Gillham (Q=0) fails closed
--  with Supported := False — it never returns a guessed altitude.

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package ADSB_Spot.Altitude is

   type Alt_Result is record
      Ok        : Boolean := False;
      Supported : Boolean := False;
      Alt_Ft    : Integer := 0;
   end record;

   procedure Decode_Qbit
     (N      : Natural;
      Result : out Alt_Result)
   with
     Pre => N <= 2047;

   procedure Decode_AC_13
     (AC13   : Unsigned_32;
      Result : out Alt_Result)
   with
     Pre => AC13 <= 8191;

end ADSB_Spot.Altitude;
