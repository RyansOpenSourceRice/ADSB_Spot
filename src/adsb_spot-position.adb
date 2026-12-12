--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

with Spark_Bits.Cursor;

package body ADSB_Spot.Position is

   procedure Decode
     (ME     : Spark_Bits.Byte_Array;
      Result : out Position_Result)
   is
      use type Spark_Bits.Error_Kind;
      Cur : Spark_Bits.Cursor.Cursor :=
        Spark_Bits.Cursor.First (ME'Length);
      TC_V, SS_V, SAF_V, ALT_V, T_V, F_V, LAT_V, LON_V : Unsigned_32;
      E : Spark_Bits.Error_Kind;
   begin
      Result := (Ok           => False,
                 Source       => None,
                 Altitude     => (Ok        => False,
                                  Supported => False,
                                  Source    => ADSB_Spot.Altitude.Barometric,
                                  Alt_Ft    => 0,
                                  Alt_M     => 0),
                 SS           => 0,
                 SAF_Or_NIC_B => False,
                 Time_Sync    => False,
                 Odd          => False,
                 Lat_CPR      => 0,
                 Lon_CPR      => 0,
                 Has_CPR      => False);

      Spark_Bits.Cursor.Read_U32 (ME, Cur, 5, TC_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;

      --  TC0 explicitly means "no position information".
      if TC_V = 0 or else TC_V = 19 or else TC_V > 22 then
         return;
      end if;

      Spark_Bits.Cursor.Read_U32 (ME, Cur, 2, SS_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 1, SAF_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 12, ALT_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;

      if TC_V >= 5 and then TC_V <= 8 then
         --  Surface message: the remaining bits are movement, track,
         --  T, F and CPR. ADSB_Spot.Surface owns movement/track; read
         --  F/LAT/LON through the shared layout below.
         Result.Source := Surface;
      elsif TC_V >= 9 and then TC_V <= 18 then
         Result.Source := Barometric;
         ADSB_Spot.Altitude.Decode_AC_12
           (ALT_V and 16#0FFF#, Result.Altitude);
      elsif TC_V >= 20 and then TC_V <= 22 then
         Result.Source := Geometric;
         ADSB_Spot.Altitude.Decode_GNSS_Height
           (Natural (ALT_V and 16#0FFF#), Result.Altitude);
      else
         --  TC1..4 (identification), TC19 (velocity): not a position.
         return;
      end if;

      Spark_Bits.Cursor.Read_U32 (ME, Cur, 1, T_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 1, F_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 17, LAT_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 17, LON_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;

      Result.Ok := True;
      if Result.Source /= Surface then
         Result.SS := Natural (SS_V and 16#03#);
         Result.SAF_Or_NIC_B := (SAF_V and 16#01#) = 1;
      end if;
      Result.Time_Sync := (T_V and 16#01#) = 1;
      Result.Odd := (F_V and 16#01#) = 1;
      Result.Lat_CPR := Natural (LAT_V and 16#1FFFF#);
      Result.Lon_CPR := Natural (LON_V and 16#1FFFF#);
      Result.Has_CPR := True;
   end Decode;

end ADSB_Spot.Position;
