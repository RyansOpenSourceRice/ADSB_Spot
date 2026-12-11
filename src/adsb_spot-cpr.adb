--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body ADSB_Spot.CPR is

   --  M mod Ni with Ni <= 59: the longitude remainder always fits here.
   --  Carrying the bound in the type keeps the int-to-float conversion
   --  downstream provable (same Zone_Count pattern as NL).
   subtype Lon_Rem is Natural range 0 .. 58;

   --  Span * (Rmd + Frac): the CPR longitude term. Kept as its own
   --  function so the nonlinear bound (product under 21600) is proved
   --  in a three-variable VC instead of inside Decode_Global's large
   --  mixed integer/float context, where solvers blow up.
   function Scaled_Lon (Span : Long_Float;
                        Rmd  : Lon_Rem;
                        Frac : Long_Float) return Long_Float
   with
     Pre  => Span in 0.0 .. 360.0 and then Frac in 0.0 .. 1.0,
     Post => Scaled_Lon'Result >= 0.0
             and then Scaled_Lon'Result < 21600.0
   is
      S : constant Long_Float := Long_Float (Rmd) + Frac;
   begin
      pragma Assert (S >= 0.0 and then S < 60.0);
      return Span * S;
   end Scaled_Lon;

   --  Branch table for NL(lat) = floor(2*pi / arccos(1 - c/cos^2(lat))),
   --  c = 1 - cos(pi/30), NZ = 15 (ICAO 9871 / RTCA DO-260B; see Sun,
   --  The 1090MHz Riddle, Ch. 5). Boundaries rounded to 3 decimals;
   --  verified against the formula over 0..87 deg: agreement everywhere
   --  except within 0.002 deg of a boundary, where either side is a
   --  fail-closed NL mismatch, never a wrong position. Special cases per
   --  the reference: lat = 0 -> 59, |lat| = 87 -> 2, |lat| > 87 -> 1.
   function NL (Lat : Long_Float) return Zone_Count is
      A : Long_Float := Lat;
   begin
      if A < 0.0 then
         A := -A;
      end if;
      if A < 10.471 then
         return 59;
      elsif A < 14.828 then
         return 58;
      elsif A < 18.186 then
         return 57;
      elsif A < 21.029 then
         return 56;
      elsif A < 23.545 then
         return 55;
      elsif A < 25.829 then
         return 54;
      elsif A < 27.939 then
         return 53;
      elsif A < 29.911 then
         return 52;
      elsif A < 31.772 then
         return 51;
      elsif A < 33.54 then
         return 50;
      elsif A < 35.229 then
         return 49;
      elsif A < 36.85 then
         return 48;
      elsif A < 38.413 then
         return 47;
      elsif A < 39.923 then
         return 46;
      elsif A < 41.387 then
         return 45;
      elsif A < 42.809 then
         return 44;
      elsif A < 44.195 then
         return 43;
      elsif A < 45.546 then
         return 42;
      elsif A < 46.867 then
         return 41;
      elsif A < 48.16 then
         return 40;
      elsif A < 49.428 then
         return 39;
      elsif A < 50.672 then
         return 38;
      elsif A < 51.894 then
         return 37;
      elsif A < 53.095 then
         return 36;
      elsif A < 54.278 then
         return 35;
      elsif A < 55.444 then
         return 34;
      elsif A < 56.593 then
         return 33;
      elsif A < 57.728 then
         return 32;
      elsif A < 58.848 then
         return 31;
      elsif A < 59.955 then
         return 30;
      elsif A < 61.049 then
         return 29;
      elsif A < 62.132 then
         return 28;
      elsif A < 63.204 then
         return 27;
      elsif A < 64.266 then
         return 26;
      elsif A < 65.319 then
         return 25;
      elsif A < 66.362 then
         return 24;
      elsif A < 67.397 then
         return 23;
      elsif A < 68.423 then
         return 22;
      elsif A < 69.443 then
         return 21;
      elsif A < 70.455 then
         return 20;
      elsif A < 71.46 then
         return 19;
      elsif A < 72.459 then
         return 18;
      elsif A < 73.452 then
         return 17;
      elsif A < 74.439 then
         return 16;
      elsif A < 75.421 then
         return 15;
      elsif A < 76.397 then
         return 14;
      elsif A < 77.368 then
         return 13;
      elsif A < 78.334 then
         return 12;
      elsif A < 79.294 then
         return 11;
      elsif A < 80.249 then
         return 10;
      elsif A < 81.198 then
         return 9;
      elsif A < 82.14 then
         return 8;
      elsif A < 83.072 then
         return 7;
      elsif A < 83.992 then
         return 6;
      elsif A < 84.892 then
         return 5;
      elsif A < 85.756 then
         return 4;
      elsif A < 86.535 then
         return 3;
      elsif A <= 87.0 then
         return 2;
      else
         return 1;
      end if;
   end NL;

   procedure Decode_Global
     (Even   : CPR_Frame;
      Odd    : CPR_Frame;
      Latest : CPR_Frame;
      Pos    : out Position)
   is
      DLAT0 : constant Long_Float := 360.0 / 60.0;
      DLAT1 : constant Long_Float := 360.0 / 59.0;
      F0 : constant Long_Float := Long_Float (Even.Lat_CPR) / 131072.0;
      F1 : constant Long_Float := Long_Float (Odd.Lat_CPR) / 131072.0;
      G0 : constant Long_Float := Long_Float (Even.Lon_CPR) / 131072.0;
      G1 : constant Long_Float := Long_Float (Odd.Lon_CPR) / 131072.0;
      J_Raw : Long_Float;
      J     : Integer;
      Rlat0 : Long_Float;
      Rlat1 : Long_Float;
      Nl0, Nl1 : Zone_Count;
      Nl_Use   : Zone_Count;
      Ni  : Zone_Count;
      M_Raw : Long_Float;
      M   : Integer;
      Lr  : Lon_Rem;
      Lat_Out : Long_Float;
      Lon_Out : Long_Float;
      Span : Long_Float;
   begin
      Pos := (others => <>);

      J_Raw := 59.0 * F0 - 60.0 * F1 + 0.5;
      pragma Assert (F0 >= 0.0 and then F0 < 1.0);
      pragma Assert (F1 >= 0.0 and then F1 < 1.0);
      pragma Assert (G0 >= 0.0 and then G0 < 1.0);
      pragma Assert (G1 >= 0.0 and then G1 < 1.0);
      if J_Raw < -2_147_483_648.0 or else J_Raw > 2_147_483_647.0 then
         return;
      end if;
      J := Integer (Long_Float'Floor (J_Raw));

      Rlat0 := DLAT0 * (Long_Float (J mod 60) + F0);
      Rlat1 := DLAT1 * (Long_Float (J mod 59) + F1);

      if Rlat0 >= 270.0 then
         Rlat0 := Rlat0 - 360.0;
      end if;
      if Rlat1 >= 270.0 then
         Rlat1 := Rlat1 - 360.0;
      end if;

      if Rlat0 < -90.0 or else Rlat0 > 90.0 then
         return;
      end if;
      if Rlat1 < -90.0 or else Rlat1 > 90.0 then
         return;
      end if;

      Nl0 := NL (Rlat0);
      Nl1 := NL (Rlat1);
      if Nl0 /= Nl1 then
         return;
      end if;
      Nl_Use := Nl0;

      if Latest.Odd then
         if Nl_Use < 2 then
            return;
         end if;
         Ni := Nl_Use - 1;
         Lat_Out := Rlat1;
      else
         --  Nl_Use is Zone_Count (1 .. 59): no lower-bound check needed.
         Ni := Nl_Use;
         Lat_Out := Rlat0;
      end if;

      --  Ni is Zone_Count (1 .. 59) by construction: no polar
      --  divide-by-zero is possible past this point.
      M_Raw := G0 * Long_Float (Nl_Use - 1) - G1 * Long_Float (Nl_Use) + 0.5;
      if M_Raw < -2_147_483_648.0 or else M_Raw > 2_147_483_647.0 then
         return;
      end if;
      M := Integer (Long_Float'Floor (M_Raw));

      Lr := M mod Ni;

      Span := 360.0 / Long_Float (Ni);
      --  Defensive fail-closed guard (mathematically unreachable with
      --  Ni in 1 .. 59): gives the prover Span in (0, 360] as a path
      --  fact instead of a nonlinear division lemma to re-derive.
      if Span <= 0.0 or else Span > 360.0 then
         return;
      end if;
      if Latest.Odd then
         Lon_Out := Scaled_Lon (Span, Lr, G1);
      else
         Lon_Out := Scaled_Lon (Span, Lr, G0);
      end if;

      if Lon_Out >= 180.0 then
         Lon_Out := Lon_Out - 360.0;
      end if;

      if Lat_Out < -90.0 or else Lat_Out > 90.0 then
         return;
      end if;
      if Lon_Out < -180.0 or else Lon_Out >= 180.0 then
         return;
      end if;

      Pos := (Ok => True, Lat => Lat_Out, Lon => Lon_Out);
   end Decode_Global;

   --  Longitude index term for the surface decoder. Kept as its own
   --  function so the two multiplications are bounded in a small VC
   --  instead of the large mixed integer/float surface context.
   function M_Index
     (G0 : Long_Float; G1 : Long_Float; Nl : Zone_Count) return Long_Float
   with
     Pre  => G0 >= 0.0 and then G0 <= 1.0
       and then G1 >= 0.0 and then G1 <= 1.0,
     Post => M_Index'Result in -59.0 .. 60.0
   is
      N : constant Long_Float := Long_Float (Nl);
   begin
      return G0 * (N - 1.0) - G1 * N + 0.5;
   end M_Index;

   --  Surface longitude scale: Span is at most 90 degrees and the
   --  fractional sum is below 59, so the product is below 5310.
   function Scaled_Surface_Lon
     (Span : Long_Float; Rmd : Lon_Rem; Frac : Long_Float)
      return Long_Float
   with
     Pre  => Span >= 0.0 and then Span <= 90.0
       and then Frac >= 0.0 and then Frac < 1.0,
     Post => Scaled_Surface_Lon'Result in 0.0 .. 6_000.0
   is
      S : constant Long_Float := Long_Float (Rmd) + Frac;
   begin
      pragma Assert (S >= 0.0 and then S <= 60.0);
      return Span * S;
   end Scaled_Surface_Lon;

   --  Surface longitude helpers, isolated so the floor/multiply VCs do
   --  not inherit the whole mixed integer/float decoder context.
   function Quadrant_Adjust
     (Lon : Long_Float; Ref_Lon : Long_Float) return Long_Float
   with
     Pre  => Lon >= 0.0 and then Lon <= 6_000.0
       and then Ref_Lon >= -180.0 and then Ref_Lon <= 180.0,
     Post => Quadrant_Adjust'Result in -6_500.0 .. 6_500.0
   is
   begin
      return Lon
        + Long_Float'Floor ((Ref_Lon - Lon + 45.0) / 90.0) * 90.0;
   end Quadrant_Adjust;

   function Normalize_Lon (Lon : Long_Float) return Long_Float
   with
     Pre => Lon >= -6_500.0 and then Lon <= 6_500.0
   is
      Q : Long_Float;
   begin
      pragma Assert (Lon + 180.0 in -6_320.0 .. 6_680.0);
      pragma Assert ((Lon + 180.0) / 360.0 in -18.0 .. 19.0);
      Q := Long_Float'Floor ((Lon + 180.0) / 360.0);
      pragma Assert (Q in -18.0 .. 18.0);
      return Lon - Q * 360.0;
   end Normalize_Lon;

   procedure Decode_Surface_Global
     (Even    : CPR_Frame;
      Odd     : CPR_Frame;
      Latest  : CPR_Frame;
      Ref_Lat : Long_Float;
      Ref_Lon : Long_Float;
      Pos     : out Position)
   is
      --  Surface CPR uses 90-degree latitude cells (NZ=19), i.e. four
      --  times the airborne 360-degree range; the 60/59 zone split is
      --  unchanged.
      DLAT0 : constant Long_Float := 90.0 / 60.0;
      DLAT1 : constant Long_Float := 90.0 / 59.0;
      F0 : constant Long_Float := Long_Float (Even.Lat_CPR) / 131072.0;
      F1 : constant Long_Float := Long_Float (Odd.Lat_CPR) / 131072.0;
      G0 : constant Long_Float := Long_Float (Even.Lon_CPR) / 131072.0;
      G1 : constant Long_Float := Long_Float (Odd.Lon_CPR) / 131072.0;
      J_Raw : Long_Float;
      J     : Integer;
      Rlat0 : Long_Float;
      Rlat1 : Long_Float;
      Nl0, Nl1 : Zone_Count;
      Nl_Use   : Zone_Count;
      Ni       : Zone_Count;
      M_Raw : Long_Float;
      M     : Integer;
      Lr    : Lon_Rem;
      Lat_Out : Long_Float;
      Lon_Out : Long_Float;
      Span : Long_Float;
   begin
      Pos := (others => <>);

      J_Raw := 59.0 * F0 - 60.0 * F1 + 0.5;
      pragma Assert (F0 >= 0.0 and then F0 < 1.0);
      pragma Assert (F1 >= 0.0 and then F1 < 1.0);
      pragma Assert (G0 >= 0.0 and then G0 < 1.0);
      pragma Assert (G1 >= 0.0 and then G1 < 1.0);
      if J_Raw < -2_147_483_648.0 or else J_Raw > 2_147_483_647.0 then
         return;
      end if;
      J := Integer (Long_Float'Floor (J_Raw));

      Rlat0 := DLAT0 * (Long_Float (J mod 60) + F0);
      Rlat1 := DLAT1 * (Long_Float (J mod 59) + F1);

      --  Pick the quadrant closest to the reference latitude. The
      --  equator and the poles encode to the same value, so they need
      --  the explicit special case.
      if Rlat0 = 0.0 then
         if Ref_Lat < -45.0 then
            Rlat0 := -90.0;
         elsif Ref_Lat > 45.0 then
            Rlat0 := 90.0;
         end if;
      elsif (Rlat0 - Ref_Lat) > 45.0 then
         Rlat0 := Rlat0 - 90.0;
      end if;

      if Rlat1 = 0.0 then
         if Ref_Lat < -45.0 then
            Rlat1 := -90.0;
         elsif Ref_Lat > 45.0 then
            Rlat1 := 90.0;
         end if;
      elsif (Rlat1 - Ref_Lat) > 45.0 then
         Rlat1 := Rlat1 - 90.0;
      end if;

      if Rlat0 < -90.0 or else Rlat0 > 90.0 then
         return;
      end if;
      if Rlat1 < -90.0 or else Rlat1 > 90.0 then
         return;
      end if;

      Nl0 := NL (Rlat0);
      Nl1 := NL (Rlat1);
      if Nl0 /= Nl1 then
         return;
      end if;
      Nl_Use := Nl0;

      if Latest.Odd then
         --  Surface uses max(NL - 1, 1); the polar clamp keeps a
         --  legitimate surface report decodable instead of rejecting
         --  it (unlike the airborne polar case).
         if Nl_Use < 2 then
            Ni := 1;
         else
            Ni := Nl_Use - 1;
         end if;
         Lat_Out := Rlat1;
      else
         Ni := Nl_Use;
         Lat_Out := Rlat0;
      end if;

      M_Raw := M_Index (G0, G1, Nl_Use);
      if M_Raw < -2_147_483_648.0 or else M_Raw > 2_147_483_647.0 then
         return;
      end if;
      M := Integer (Long_Float'Floor (M_Raw));

      Lr := M mod Ni;

      Span := 90.0 / Long_Float (Ni);
      if Span <= 0.0 or else Span > 90.0 then
         return;
      end if;
      if Latest.Odd then
         Lon_Out := Scaled_Surface_Lon (Span, Lr, G1);
      else
         Lon_Out := Scaled_Surface_Lon (Span, Lr, G0);
      end if;

      --  Surface longitude is ambiguous modulo 90 degrees; move it by
      --  whole quadrants towards the reference, then normalise.
      Lon_Out := Quadrant_Adjust (Lon_Out, Ref_Lon);
      Lon_Out := Normalize_Lon (Lon_Out);

      if Lat_Out < -90.0 or else Lat_Out > 90.0 then
         return;
      end if;
      if Lon_Out < -180.0 or else Lon_Out >= 180.0 then
         return;
      end if;

      Pos := (Ok => True, Lat => Lat_Out, Lon => Lon_Out);
   end Decode_Surface_Global;

end ADSB_Spot.CPR;
