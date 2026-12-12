--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

with Spark_Bits.Cursor;

package body ADSB_Spot.Surface is

   procedure Decode_Movement
     (Movement : Natural;
      Result   : out Movement_Result)
   is
      M : constant Long_Float := Long_Float (Movement);
   begin
      Result := (Ok => False, Available => False, Speed_Kt => 0.0);

      if Movement = 0 then
         --  No movement information; not an error.
         Result.Ok := True;
         return;
      end if;

      if Movement >= 125 then
         --  Reserved codes: fail closed rather than invent a speed.
         return;
      end if;

      Result.Ok := True;
      Result.Available := True;

      if Movement = 1 then
         Result.Speed_Kt := 0.0;                       --  stopped
      elsif Movement <= 8 then
         Result.Speed_Kt := 0.125 + (M - 2.0) * 0.125;
      elsif Movement <= 12 then
         Result.Speed_Kt := 1.0 + (M - 9.0) * 0.25;
      elsif Movement <= 38 then
         Result.Speed_Kt := 2.0 + (M - 13.0) * 0.5;
      elsif Movement <= 93 then
         Result.Speed_Kt := 15.0 + (M - 39.0);
      elsif Movement <= 108 then
         Result.Speed_Kt := 70.0 + (M - 94.0) * 2.0;
      elsif Movement <= 123 then
         Result.Speed_Kt := 100.0 + (M - 109.0) * 5.0;
      else
         --  Movement = 124: 175 kt or greater.
         Result.Speed_Kt := 175.0;
      end if;
   end Decode_Movement;

   procedure Decode
     (ME     : Spark_Bits.Byte_Array;
      Result : out Surface_Result)
   is
      use type Spark_Bits.Error_Kind;
      Cur : Spark_Bits.Cursor.Cursor :=
        Spark_Bits.Cursor.First (ME'Length);
      TC_V, MOV_V, S_V, TRK_V, T_V, F_V, LAT_V, LON_V : Unsigned_32;
      E : Spark_Bits.Error_Kind;
      Mov_Result : Movement_Result;
   begin
      Result := (Ok              => False,
                 TC              => 0,
                 Movement        => 0,
                 Speed_Available => False,
                 Speed_Kt        => 0.0,
                 Track_Valid     => False,
                 Track_Deg       => 0.0,
                 Time_Sync       => False,
                 Odd             => False,
                 Lat_CPR         => 0,
                 Lon_CPR         => 0,
                 Has_CPR         => False);

      Spark_Bits.Cursor.Read_U32 (ME, Cur, 5, TC_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      if TC_V < 5 or else TC_V > 8 then
         return;
      end if;

      Spark_Bits.Cursor.Read_U32 (ME, Cur, 7, MOV_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 1, S_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (ME, Cur, 7, TRK_V, E);
      if E /= Spark_Bits.None then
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
      Spark_Bits.Cursor.Peek_U32 (ME, Cur, 17, LON_V, E);
      if E /= Spark_Bits.None then
         return;
      end if;

      Decode_Movement (Natural (MOV_V and 16#7F#), Mov_Result);
      if not Mov_Result.Ok then
         return;
      end if;

      Result.Ok := True;
      Result.TC := Natural (TC_V and 16#1F#);
      Result.Movement := Natural (MOV_V and 16#7F#);
      Result.Speed_Available := Mov_Result.Available;
      Result.Speed_Kt := Mov_Result.Speed_Kt;
      Result.Track_Valid := (S_V and 16#01#) = 1;
      if (S_V and 16#01#) = 1 then
         Result.Track_Deg := Long_Float (TRK_V and 16#7F#) * (360.0 / 128.0);
      end if;
      Result.Time_Sync := (T_V and 16#01#) = 1;
      Result.Odd := (F_V and 16#01#) = 1;
      Result.Lat_CPR := Natural (LAT_V and 16#1FFFF#);
      Result.Lon_CPR := Natural (LON_V and 16#1FFFF#);
      Result.Has_CPR := True;
   end Decode;

end ADSB_Spot.Surface;
