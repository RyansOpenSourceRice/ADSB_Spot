--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Shared hex-string helper for the AUnit suites (test code only,
--  not part of the SPARK proof closure).

with Spark_Bits;

package Adsbspot_Tests.Hex is

   function Nibble (C : Character) return Natural;

   function To_Bytes (Hex : String) return Spark_Bits.Byte_Array;

end Adsbspot_Tests.Hex;
