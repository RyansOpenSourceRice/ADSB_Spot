--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with Interfaces; use Interfaces;

package body Adsbspot_Tests.Hex is

   function Nibble (C : Character) return Natural is
   begin
      case C is
         when '0' .. '9' =>
            return Character'Pos (C) - Character'Pos ('0');
         when 'a' .. 'f' =>
            return Character'Pos (C) - Character'Pos ('a') + 10;
         when 'A' .. 'F' =>
            return Character'Pos (C) - Character'Pos ('A') + 10;
         when others =>
            return 0;
      end case;
   end Nibble;

   function To_Bytes (Hex : String) return Spark_Bits.Byte_Array is
      N : constant Natural := Hex'Length / 2;
      Result : Spark_Bits.Byte_Array (1 .. N);
      Hi, Lo : Natural;
   begin
      for I in 0 .. N - 1 loop
         Hi := Nibble (Hex (Hex'First + I * 2));
         Lo := Nibble (Hex (Hex'First + I * 2 + 1));
         Result (Result'First + I) := Unsigned_8 (Hi * 16 + Lo);
      end loop;
      return Result;
   end To_Bytes;

end Adsbspot_Tests.Hex;
