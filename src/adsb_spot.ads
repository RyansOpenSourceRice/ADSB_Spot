--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Root package: shared scalar types for the Mode S / ADS-B 1090ES decoder.
--  Unofficial implementation; no affiliation with ICAO, EUROCAE, or
--  dump1090 authors. All decoders are fail-closed (Ok := False), no
--  exceptions, SPARK Silver.

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package ADSB_Spot is

   type Downlink_Format is
     (DF_0, DF_4, DF_5, DF_11, DF_16, DF_17, DF_18, DF_19,
      DF_20, DF_21, DF_24, DF_Unknown);

   subtype ICAO_Address is Unsigned_32 range 0 .. 16#FF_FFFF#;

   subtype Type_Code is Natural range 0 .. 31;

   subtype CPR_Value is Natural range 0 .. 131_071;

   subtype Callsign_String is String (1 .. 8);

   Short_Frame_Bytes : constant := 7;
   Long_Frame_Bytes  : constant := 14;

end ADSB_Spot;
