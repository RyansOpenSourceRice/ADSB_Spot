--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

package body ADSB_Spot.Callsign is

   procedure To_Char (V : Sextet; C : out Character; Ok : out Boolean) is
   begin
      C := ' ';
      Ok := False;
      if V = 32 then
         C := ' ';
         Ok := True;
      elsif V in 1 .. 26 then
         C := Character'Val (Character'Pos ('A') + Natural (V) - 1);
         Ok := True;
      elsif V in 48 .. 57 then
         C := Character'Val (Character'Pos ('0') + Natural (V) - 48);
         Ok := True;
      else
         Ok := False;
      end if;
   end To_Char;

   procedure Decode
     (Values : Sextet_Array;
      Result : out Callsign_Result)
   is
      C  : Character;
      Ok : Boolean;
   begin
      Result := (Ok => False, Text => [others => ' ']);
      for I in 0 .. 7 loop
         pragma Loop_Invariant (True);
         To_Char (Values (Values'First + I), C, Ok);
         if not Ok then
            Result := (Ok => False, Text => [others => ' ']);
            return;
         end if;
         Result.Text (Result.Text'First + I) := C;
      end loop;
      Result.Ok := True;
   end Decode;

end ADSB_Spot.Callsign;
