--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  TC19 airborne velocity, subtypes 1-2 (ground speed; subsonic/supersonic).
--  Returns signed E-W / N-S components (kt) and vertical rate (ft/min).
--  Per Sun, The 1090MHz Riddle, Ch. 7: speed = value - 1 (x4 supersonic),
--  vertical = +/-64*(VR - 1) fpm; rate 0 means "no information".
--  Heading and speed magnitude are caller-side trig (out of the Silver
--  closure by design). Vr_Available is False when VR = 0; horizontal
--  components are still decoded.

pragma SPARK_Mode (On);

package ADSB_Spot.Velocity is

   type Vel_Result is record
      Ok           : Boolean := False;
      Supersonic   : Boolean := False;
      Vx_Kt        : Integer := 0;
      Vy_Kt        : Integer := 0;
      Vr_Available : Boolean := False;
      Vr_Fpm       : Integer := 0;
   end record;

   procedure Decode_Airborne
     (Sub_Type  : Natural;
      Ew_Sign   : Boolean;
      Ew_Rate   : Natural;
      Ns_Sign   : Boolean;
      Ns_Rate   : Natural;
      Vr_Sign   : Boolean;
      Vr_Rate   : Natural;
      Result    : out Vel_Result)
   with
     Pre => Sub_Type in 1 .. 2
       and then Ew_Rate <= 1023
       and then Ns_Rate <= 1023
       and then Vr_Rate <= 511;

end ADSB_Spot.Velocity;
