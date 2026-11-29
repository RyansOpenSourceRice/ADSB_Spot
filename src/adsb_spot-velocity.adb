--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body ADSB_Spot.Velocity is

   procedure Decode_Airborne
     (Sub_Type  : Natural;
      Ew_Sign   : Boolean;
      Ew_Rate   : Natural;
      Ns_Sign   : Boolean;
      Ns_Rate   : Natural;
      Vr_Sign   : Boolean;
      Vr_Rate   : Natural;
      Result    : out Vel_Result)
   is
      Scale : Integer;
      Mag_Ew, Mag_Ns : Integer;
      Vx, Vy : Integer;
   begin
      Result := (others => <>);

      if Sub_Type = 1 then
         Scale := 1;
         Result.Supersonic := False;
      elsif Sub_Type = 2 then
         Scale := 4;
         Result.Supersonic := True;
      else
         return;
      end if;

      --  Rate 0 in either horizontal block means no velocity information.
      if Ew_Rate = 0 or else Ns_Rate = 0 then
         return;
      end if;
      if Ew_Rate > 1023 or else Ns_Rate > 1023 or else Vr_Rate > 511 then
         return;
      end if;

      --  Max encodable: (1023 - 1) * 4 = 4088 kt; well within Integer.
      Mag_Ew := (Ew_Rate - 1) * Scale;
      Mag_Ns := (Ns_Rate - 1) * Scale;

      if Ew_Sign then
         Vx := -Mag_Ew;
      else
         Vx := Mag_Ew;
      end if;

      if Ns_Sign then
         Vy := -Mag_Ns;
      else
         Vy := Mag_Ns;
      end if;

      Result := (Ok           => True,
                 Supersonic   => Result.Supersonic,
                 Vx_Kt        => Vx,
                 Vy_Kt        => Vy,
                 Vr_Available => Vr_Rate /= 0,
                 Vr_Fpm       => 0);

      --  Vertical rate: 9-bit value, 64 ft/min LSB, sign 0 = up, 1 = down.
      --  VR = 0 carries no vertical information (Riddle Ch. 7); the
      --  horizontal components above remain valid.
      if Vr_Rate /= 0 then
         if Vr_Sign then
            Result.Vr_Fpm := -((Integer (Vr_Rate) - 1) * 64);
         else
            Result.Vr_Fpm := (Integer (Vr_Rate) - 1) * 64;
         end if;
      end if;
   end Decode_Airborne;

end ADSB_Spot.Velocity;
