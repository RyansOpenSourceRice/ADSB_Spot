--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0

pragma SPARK_Mode (On);

with Spark_Bits.Cursor;
with Spark_Bits.CRC_Mode_S;

package body ADSB_Spot.Decoder is

   procedure Get_DF
     (Frame : Spark_Bits.Byte_Array;
      DF    : out Downlink_Format;
      Raw   : out Natural;
      Ok    : out Boolean)
   is
      use type Spark_Bits.Error_Kind;
      Cur   : Spark_Bits.Cursor.Cursor := Spark_Bits.Cursor.First (Frame'Length);
      Value : Unsigned_32;
      Error : Spark_Bits.Error_Kind;
   begin
      DF := DF_Unknown;
      Raw := 0;
      Ok := False;
      Spark_Bits.Cursor.Peek_U32 (Frame, Cur, 5, Value, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      if Value > 31 then
         return;
      end if;
      Raw := Natural (Value);
      DF := To_DF (Raw);
      Ok := True;
   end Get_DF;

   procedure Get_ICAO
     (Frame : Spark_Bits.Byte_Array;
      ICAO  : out ICAO_Address;
      Ok    : out Boolean)
   is
      use type Spark_Bits.Error_Kind;
      Cur   : Spark_Bits.Cursor.Cursor := Spark_Bits.Cursor.First (Frame'Length);
      Value : Unsigned_32;
      Error : Spark_Bits.Error_Kind;
      Dummy : Unsigned_32;
      DF    : Downlink_Format;
      Raw   : Natural;
      Ok_DF : Boolean;
   begin
      ICAO := 0;
      Ok := False;
      Get_DF (Frame, DF, Raw, Ok_DF);
      if not Ok_DF then
         return;
      end if;
      if DF /= DF_11 and then DF /= DF_17 and then DF /= DF_18 then
         return;
      end if;
      pragma Unreferenced (Raw);
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 5, Dummy, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 3, Dummy, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Peek_U32 (Frame, Cur, 24, Value, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      if Value > 16#FF_FFFF# then
         return;
      end if;
      ICAO := ICAO_Address (Value);
      Ok := True;
   end Get_ICAO;

   procedure Get_Type_Code
     (Frame : Spark_Bits.Byte_Array;
      TC    : out Type_Code;
      Ok    : out Boolean)
   is
      use type Spark_Bits.Error_Kind;
      Cur   : Spark_Bits.Cursor.Cursor := Spark_Bits.Cursor.First (Frame'Length);
      Dummy : Unsigned_32;
      Value : Unsigned_32;
      Error : Spark_Bits.Error_Kind;
   begin
      TC := 0;
      Ok := False;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 5, Dummy, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 3, Dummy, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Read_U32 (Frame, Cur, 24, Dummy, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      Spark_Bits.Cursor.Peek_U32 (Frame, Cur, 5, Value, Error);
      if Error /= Spark_Bits.None then
         return;
      end if;
      if Value > 31 then
         return;
      end if;
      TC := Type_Code (Value);
      Ok := True;
   end Get_Type_Code;

   function PI_Field (Frame : Spark_Bits.Byte_Array) return Unsigned_32
   with
     Pre  => Frame'Length = Short_Frame_Bytes
             or else Frame'Length = Long_Frame_Bytes,
     Post => PI_Field'Result <= 16#FF_FFFF#
   is
      B0 : constant Unsigned_32 := Unsigned_32 (Frame (Frame'Last - 2));
      B1 : constant Unsigned_32 := Unsigned_32 (Frame (Frame'Last - 1));
      B2 : constant Unsigned_32 := Unsigned_32 (Frame (Frame'Last));
   begin
      return B0 * 65536 + B1 * 256 + B2;
   end PI_Field;

   function CRC_Data (Frame : Spark_Bits.Byte_Array)
     return Spark_Bits.CRC_Mode_S.CRC_Value
   with
     Pre => Frame'Length = Short_Frame_Bytes
             or else Frame'Length = Long_Frame_Bytes
   is
   begin
      pragma Assert (Frame'Last >= Frame'First + 3);
      return Spark_Bits.CRC_Mode_S.Calculate
        (Frame (Frame'First .. Frame'Last - 3));
   end CRC_Data;

   procedure Validate_Squitter
     (Frame : Spark_Bits.Byte_Array;
      Ok    : out Boolean)
   is
   begin
      Ok := (Unsigned_32 (CRC_Data (Frame)) = PI_Field (Frame));
   end Validate_Squitter;

   procedure Validate_Addressed
     (Frame   : Spark_Bits.Byte_Array;
      Address : ICAO_Address;
      Ok      : out Boolean)
   is
      use type Spark_Bits.CRC_Mode_S.CRC_Value;
      C : constant Spark_Bits.CRC_Mode_S.CRC_Value := CRC_Data (Frame);
      P : constant Spark_Bits.CRC_Mode_S.CRC_Value :=
        Spark_Bits.CRC_Mode_S.CRC_Value (PI_Field (Frame));
      A : constant Spark_Bits.CRC_Mode_S.CRC_Value :=
        Spark_Bits.CRC_Mode_S.CRC_Value (Unsigned_32 (Address));
   begin
      Ok := ((C xor A) = P);
   end Validate_Addressed;

   procedure Decode_Frame
     (Frame : Spark_Bits.Byte_Array;
      Info  : out Frame_Info)
   is
      DF     : Downlink_Format;
      Raw    : Natural;
      Ok_DF  : Boolean;
      ICAO   : ICAO_Address;
      Ok_AA  : Boolean;
      TC     : Type_Code;
      Ok_TC  : Boolean;
      Ok_Sq  : Boolean;
      Ok_Ad  : Boolean;
   begin
      Info := (others => <>);
      Info.Is_Long_Frame := (Frame'Length = Long_Frame_Bytes);

      Get_DF (Frame, DF, Raw, Ok_DF);
      if not Ok_DF then
         return;
      end if;
      Info.DF := DF;
      Info.DF_Raw := Raw;

      if DF = DF_Unknown then
         return;
      end if;

      Get_ICAO (Frame, ICAO, Ok_AA);
      Info.ICAO := ICAO;
      Info.Has_ICAO := Ok_AA;

      if DF = DF_18 then
         Info.CF :=
           Natural (Unsigned_32 (Frame (Frame'First)) and 16#07#);
         Info.Has_CF := True;
      end if;

      if Info.Is_Long_Frame then
         Info.ME_Present := True;
         if DF = DF_17 or else DF = DF_18 then
            Get_Type_Code (Frame, TC, Ok_TC);
            Info.TC := TC;
            Info.Has_TC := Ok_TC;
            Info.ME_Data :=
              Frame (Frame'First + 4 .. Frame'First + 10);
            Info.Has_ME_Data := True;
         elsif DF = DF_20 or else DF = DF_21 then
            --  Comm-B MB: bits 33..88 (7 bytes at offset 4).
            Info.MB :=
              Frame (Frame'First + 4 .. Frame'First + 10);
            Info.Has_MB := True;
         elsif DF = DF_24 then
            --  Comm-D: KE = bit 4, ND = bits 5..8, MD = bits 9..88.
            Info.KE :=
              (Unsigned_32 (Frame (Frame'First)) and 16#10#) /= 0;
            Info.ND :=
              Natural (Unsigned_32 (Frame (Frame'First)) and 16#0F#);
            Info.MD :=
              Frame (Frame'First + 1 .. Frame'First + 10);
            Info.Has_MD := True;
         end if;
      end if;

      Validate_Squitter (Frame, Ok_Sq);
      Info.CRC_Squitter_Ok := Ok_Sq;

      Ok_Ad := False;
      if Ok_AA then
         Validate_Addressed (Frame, ICAO, Ok_Ad);
         Info.CRC_Addressed_Ok := Ok_Ad;
      end if;

      case DF is
         when DF_17 | DF_18 =>
            Info.Ok := Ok_Sq and then Info.Has_TC;
         when DF_11 =>
            Info.Ok := Ok_Sq;
         when DF_0 | DF_4 | DF_5 | DF_20 | DF_21 =>
            Info.Ok := Ok_Ad;
         when DF_24 =>
            --  Comm-D carries AP; authenticate with Validate_Addressed.
            Info.Ok := False;
         when others =>
            Info.Ok := False;
      end case;
   end Decode_Frame;

end ADSB_Spot.Decoder;
