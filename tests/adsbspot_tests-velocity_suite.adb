--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

with AUnit; use AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases; use AUnit.Test_Cases;
with AUnit.Test_Suites;
with ADSB_Spot.Velocity;

package body Adsbspot_Tests.Velocity_Suite is

   type Test is new Test_Cases.Test_Case with null record;

   overriding function Name (T : Test) return Message_String;
   overriding procedure Register_Tests (T : in out Test);

   procedure Test_Subsonic (T : in out Test_Cases.Test_Case'Class);
   procedure Test_No_Data (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Supersonic (T : in out Test_Cases.Test_Case'Class);
   procedure Test_Riddle_MsgA (T : in out Test_Cases.Test_Case'Class);
   procedure Test_No_Vertical_Info (T : in out Test_Cases.Test_Case'Class);

   overriding function Name (T : Test) return Message_String is
   begin
      pragma Unreferenced (T);
      return Format ("Velocity");
   end Name;

   overriding procedure Register_Tests (T : in out Test) is
   begin
      Registration.Register_Routine
        (T, Test_Subsonic'Access, "100 kt east + 640 fpm");
      Registration.Register_Routine
        (T, Test_No_Data'Access, "rate 0 fails closed");
      Registration.Register_Routine
        (T, Test_Supersonic'Access, "supersonic x4 scale");
      Registration.Register_Routine
        (T, Test_Riddle_MsgA'Access, "Riddle Ch. 7 msg A");
      Registration.Register_Routine
        (T, Test_No_Vertical_Info'Access, "VR=0 no vertical info");
   end Register_Tests;

   procedure Test_Subsonic (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Velocity.Vel_Result;
   begin
      ADSB_Spot.Velocity.Decode_Airborne
        (Sub_Type => 1, Ew_Sign => False, Ew_Rate => 101,
         Ns_Sign => False, Ns_Rate => 1,
         Vr_Sign => False, Vr_Rate => 11, Result => R);
      Assert (R.Ok, "decode ok");
      Assert (not R.Supersonic, "subsonic");
      Assert (R.Vx_Kt = 100, "100 kt east");
      Assert (R.Vy_Kt = 0, "0 kt north");
      Assert (R.Vr_Available, "vertical available");
      Assert (R.Vr_Fpm = 640, "640 fpm up");
   end Test_Subsonic;

   procedure Test_No_Data (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Velocity.Vel_Result;
   begin
      ADSB_Spot.Velocity.Decode_Airborne
        (Sub_Type => 1, Ew_Sign => False, Ew_Rate => 0,
         Ns_Sign => False, Ns_Rate => 50,
         Vr_Sign => False, Vr_Rate => 11, Result => R);
      Assert (not R.Ok, "rate 0 is no-data, not 0 kt");
   end Test_No_Data;

   procedure Test_Supersonic (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : ADSB_Spot.Velocity.Vel_Result;
   begin
      ADSB_Spot.Velocity.Decode_Airborne
        (Sub_Type => 2, Ew_Sign => True, Ew_Rate => 101,
         Ns_Sign => False, Ns_Rate => 51,
         Vr_Sign => True, Vr_Rate => 11, Result => R);
      Assert (R.Ok, "decode ok");
      Assert (R.Supersonic, "supersonic");
      Assert (R.Vx_Kt = -400, "-400 kt (west)");
      Assert (R.Vy_Kt = 200, "200 kt (north)");
      Assert (R.Vr_Available, "vertical available");
      Assert (R.Vr_Fpm = -640, "-640 fpm");
   end Test_Supersonic;

   procedure Test_Riddle_MsgA (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Riddle Ch. 7 Message A: ST1, Sew=1/Vew=9, Sns=1/Vns=160,
      --  Svr=1/VR=14 -> Vx=-8, Vy=-159, VS=-832 fpm.
      R : ADSB_Spot.Velocity.Vel_Result;
   begin
      ADSB_Spot.Velocity.Decode_Airborne
        (Sub_Type => 1, Ew_Sign => True, Ew_Rate => 9,
         Ns_Sign => True, Ns_Rate => 160,
         Vr_Sign => True, Vr_Rate => 14, Result => R);
      Assert (R.Ok, "decode ok");
      Assert (R.Vx_Kt = -8, "Vx -8");
      Assert (R.Vy_Kt = -159, "Vy -159");
      Assert (R.Vr_Available, "vertical available");
      Assert (R.Vr_Fpm = -832, "-832 fpm");
   end Test_Riddle_MsgA;

   procedure Test_No_Vertical_Info (T : in out Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  VR = 0 means no vertical information (Riddle Ch. 7): the
      --  horizontal components still decode.
      R : ADSB_Spot.Velocity.Vel_Result;
   begin
      ADSB_Spot.Velocity.Decode_Airborne
        (Sub_Type => 1, Ew_Sign => False, Ew_Rate => 101,
         Ns_Sign => False, Ns_Rate => 50,
         Vr_Sign => False, Vr_Rate => 0, Result => R);
      Assert (R.Ok, "horizontal still ok");
      Assert (not R.Vr_Available, "vertical unavailable");
      Assert (R.Vx_Kt = 100, "100 kt east");
      Assert (R.Vy_Kt = 49, "49 kt north");
   end Test_No_Vertical_Info;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      S : constant Access_Test_Suite := New_Suite;
   begin
      S.Add_Test (new Test);
      return S;
   end Suite;

end Adsbspot_Tests.Velocity_Suite;
