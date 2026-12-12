--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit.Test_Suites; use AUnit.Test_Suites;
with Adsbspot_Tests.Decoder_Suite;
with Adsbspot_Tests.CPR_Suite;
with Adsbspot_Tests.Altitude_Suite;
with Adsbspot_Tests.Callsign_Suite;
with Adsbspot_Tests.Velocity_Suite;
with Adsbspot_Tests.Surface_Suite;
with Adsbspot_Tests.Position_Suite;

package body Adsbspot_Tests is

   Result : aliased Test_Suite;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
   begin
      Add_Test (Result'Access, Decoder_Suite.Suite);
      Add_Test (Result'Access, CPR_Suite.Suite);
      Add_Test (Result'Access, Altitude_Suite.Suite);
      Add_Test (Result'Access, Callsign_Suite.Suite);
      Add_Test (Result'Access, Velocity_Suite.Suite);
      Add_Test (Result'Access, Surface_Suite.Suite);
      Add_Test (Result'Access, Position_Suite.Suite);
      return Result'Access;
   end Suite;

end Adsbspot_Tests;
