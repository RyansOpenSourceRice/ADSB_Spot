--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body ADSB_Spot.Altitude is

   procedure Decode_Qbit
     (N      : Natural;
      Result : out Alt_Result)
   is
   begin
      Result := (others => <>);
      Result.Supported := True;
      Result.Alt_Ft := Integer (N) * 25 - 1000;
      Result.Ok := True;
   end Decode_Qbit;

   procedure Decode_AC_13
     (AC13   : Unsigned_32;
      Result : out Alt_Result)
   is
      Q : constant Unsigned_32 := AC13 and 16#10#;
      Hi : constant Unsigned_32 := (AC13 and 16#1FE0#) / 32;
      Lo : constant Unsigned_32 := AC13 and 16#0F#;
      N  : Natural;
   begin
      Result := (others => <>);
      if Q = 0 then
         Result.Supported := False;
         Result.Ok := False;
         return;
      end if;
      --  Q=1: N is the 11-bit value {Hi(7) & Lo(4)}.
      if Hi > 127 or else Lo > 15 then
         return;
      end if;
      N := Natural (Hi * 16 + Lo);
      Decode_Qbit (N, Result);
   end Decode_AC_13;

end ADSB_Spot.Altitude;
