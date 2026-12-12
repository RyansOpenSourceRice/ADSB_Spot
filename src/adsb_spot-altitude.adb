--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);


package body ADSB_Spot.Altitude is

   --  Reflected-Gray to binary for a value of at most 8 bits. The
   --  standard successive-shift fold (also used by pyModeS) yields the
   --  plain binary counter for the 500 ft and 100 ft Gillham digits.
   function Gray_To_Binary (Gray : Unsigned_32) return Unsigned_32
   with
     Pre  => Gray <= 16#FF#,
     Post => Gray_To_Binary'Result <= 16#FF#
   is
      V : Unsigned_32 := Gray;
   begin
      V := V xor Shift_Right (V, 8);
      V := V xor Shift_Right (V, 4);
      V := V xor Shift_Right (V, 2);
      V := V xor Shift_Right (V, 1);
      return V and 16#FF#;
   end Gray_To_Binary;

   --  Gillham (Q=0) decode. The 13-bit field carries the legacy Mode C
   --  digits C1 C2 C4 (100 ft) and A1 A2 A4 / B1 B2 B4 / D2 D4
   --  (500 ft). Reorder the non-M non-Q bits into the sequence
   --  D2 D4 A1 A2 A4 B1 B2 B4 C1 C2 C4, Gray-decode the 8-bit and
   --  3-bit halves, and apply the Mode C -1300 ft offset.
   procedure Decode_Gillham
     (AC13   : Unsigned_32;
      Result : out Alt_Result)
   with
     Pre  => AC13 <= 16#1FFF#,
     Post => (if Result.Ok then Result.Supported)
   is
      GC500 : Unsigned_32 := 0;
      GC100 : Unsigned_32 := 0;
      N500  : Unsigned_32;
      N100  : Unsigned_32;
      Alt   : Integer;
   begin
      Result := (Ok        => False,
                 Supported => True,
                 Source    => Barometric,
                 Alt_Ft    => 0,
                 Alt_M     => 0);

      --  All-zero AC is the "altitude unavailable" code.
      if AC13 = 0 then
         return;
      end if;

      --  A Gillham altitude with all three C digits zero is invalid.
      if (AC13 and 16#1500#) = 0 then
         return;
      end if;

      if (AC13 and 16#0004#) /= 0 then      --  D2
         GC500 := GC500 or 16#80#;
      end if;
      if (AC13 and 16#0001#) /= 0 then      --  D4
         GC500 := GC500 or 16#40#;
      end if;
      if (AC13 and 16#0800#) /= 0 then      --  A1
         GC500 := GC500 or 16#20#;
      end if;
      if (AC13 and 16#0200#) /= 0 then      --  A2
         GC500 := GC500 or 16#10#;
      end if;
      if (AC13 and 16#0080#) /= 0 then      --  A4
         GC500 := GC500 or 16#08#;
      end if;
      if (AC13 and 16#0020#) /= 0 then      --  B1
         GC500 := GC500 or 16#04#;
      end if;
      if (AC13 and 16#0008#) /= 0 then      --  B2
         GC500 := GC500 or 16#02#;
      end if;
      if (AC13 and 16#0002#) /= 0 then      --  B4
         GC500 := GC500 or 16#01#;
      end if;
      if (AC13 and 16#1000#) /= 0 then      --  C1
         GC100 := GC100 or 16#04#;
      end if;
      if (AC13 and 16#0400#) /= 0 then      --  C2
         GC100 := GC100 or 16#02#;
      end if;
      if (AC13 and 16#0100#) /= 0 then      --  C4
         GC100 := GC100 or 16#01#;
      end if;

      N500 := Gray_To_Binary (GC500);
      N100 := Gray_To_Binary (GC100);

      --  0, 5 and 6 are not valid 100 ft digits; 7 is a Gray alias
      --  for 5.
      if N100 = 0 or else N100 = 5 or else N100 = 6 then
         return;
      end if;
      if N100 > 4 and then N100 /= 7 then
         return;
      end if;
      if N100 = 7 then
         N100 := 5;
      end if;
      if N100 > 5 then
         return;
      end if;

      --  Odd 500 ft counts run the 100 ft digit backwards.
      if (N500 mod 2) = 1 then
         N100 := 6 - N100;
      end if;
      if N100 > 5 then
         return;
      end if;

      Alt := Integer (N500) * 500 + Integer (N100) * 100 - 1300;
      if Alt < -1200 then
         return;
      end if;

      Result.Ok := True;
      Result.Alt_Ft := Alt;
   end Decode_Gillham;

   procedure Decode_Qbit
     (N      : Natural;
      Result : out Alt_Result)
   is
   begin
      Result := (Ok        => True,
                 Supported => True,
                 Source    => Barometric,
                 Alt_Ft    => Integer (N) * 25 - 1000,
                 Alt_M     => 0);
   end Decode_Qbit;

   procedure Decode_AC_13
     (AC13   : Unsigned_32;
      Result : out Alt_Result)
   is
      M : constant Unsigned_32 := AC13 and 16#0040#;
      Q : constant Unsigned_32 := AC13 and 16#0010#;
      N : Natural;
   begin
      Result := (Ok        => False,
                 Supported => True,
                 Source    => Barometric,
                 Alt_Ft    => 0,
                 Alt_M     => 0);

      --  M=1 selects a metric encoding that is not part of this
      --  contract: fail closed rather than reinterpret the bits.
      if M /= 0 then
         Result.Supported := False;
         return;
      end if;

      if Q = 0 then
         Decode_Gillham (AC13, Result);
         return;
      end if;

      --  Remove M (bit 6) and Q (bit 4); the 11 remaining bits are
      --  N in 25 ft units.
      N := Natural (((AC13 and 16#1F80#) / 4)
                    or ((AC13 and 16#0020#) / 2)
                    or (AC13 and 16#000F#));
      Decode_Qbit (N, Result);
   end Decode_AC_13;

   procedure Decode_AC_12
     (AC12   : Unsigned_32;
      Result : out Alt_Result)
   is
      --  Re-insert M=0 at bit 6 so the AC13 decoder owns one
      --  implementation of the Q/Gillham logic.
      AC13 : constant Unsigned_32 :=
        ((AC12 and 16#0FC0#) * 2) or (AC12 and 16#003F#);
   begin
      Decode_AC_13 (AC13, Result);
   end Decode_AC_12;

   procedure Decode_GNSS_Height
     (Meters : Natural;
      Result : out Alt_Result)
   is
      Feet : Long_Float;
   begin
      Result := (Ok        => Meters /= 0,
                 Supported => True,
                 Source    => Geometric,
                 Alt_Ft    => 0,
                 Alt_M     => Integer (Meters));

      if Meters = 0 then
         --  Zero is the "GNSS height not available" code.
         return;
      end if;

      Feet := Long_Float (Meters) * 3.28084;
      pragma Assert (Feet >= 3.0 and then Feet <= 13_436.0);
      declare
         Rounded : constant Long_Float := Long_Float'Rounding (Feet);
      begin
         pragma Assert (Rounded >= 0.0 and then Rounded <= 13_436.0);
         Result.Alt_Ft := Integer (Rounded);
      end;
   end Decode_GNSS_Height;

end ADSB_Spot.Altitude;
