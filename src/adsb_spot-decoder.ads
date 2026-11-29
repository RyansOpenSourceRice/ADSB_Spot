--  Copyright 2026 Ryan
--  SPDX-License-Identifier: Apache-2.0
--
--  Frame dispatcher + CRC validators over Spark_Bits.Cursor.
--  Squitters (DF17/18, DF11 II=0): CRC over data bytes must equal the
--  transmitted PI field. Addressed replies (DF0/4/5/20/21):
--  CRC over data bytes XOR the AA field must equal PI.

pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with Spark_Bits;

package ADSB_Spot.Decoder is

   type Frame_Info is record
      Ok               : Boolean := False;
      DF               : Downlink_Format := DF_Unknown;
      DF_Raw           : Natural := 0;
      ICAO             : ICAO_Address := 0;
      Has_ICAO         : Boolean := False;
      Is_Long_Frame    : Boolean := False;
      ME_Present       : Boolean := False;
      TC               : Type_Code := 0;
      Has_TC           : Boolean := False;
      CRC_Squitter_Ok  : Boolean := False;
      CRC_Addressed_Ok : Boolean := False;
   end record;

   function To_DF (Raw : Natural) return Downlink_Format is
     (case Raw is
        when 0  => DF_0,
        when 4  => DF_4,
        when 5  => DF_5,
        when 11 => DF_11,
        when 16 => DF_16,
        when 17 => DF_17,
        when 18 => DF_18,
        when 19 => DF_19,
        when 20 => DF_20,
        when 21 => DF_21,
        when 24 => DF_24,
        when others => DF_Unknown)
   with Pre => Raw <= 31;

   procedure Get_DF
     (Frame : Spark_Bits.Byte_Array;
      DF    : out Downlink_Format;
      Raw   : out Natural;
      Ok    : out Boolean)
   with
     Pre  => Frame'Length = Short_Frame_Bytes
             or else Frame'Length = Long_Frame_Bytes,
     Post => (if Ok then Raw <= 31 and then DF = To_DF (Raw));

   --  Only DF11/17/18 carry the address in the clear (bits 9-32).
   --  DF0/4/5/16/20/21/24 carry it XORed into the parity overlay, so
   --  there is nothing to extract: Ok is False and ICAO is 0.
   procedure Get_ICAO
     (Frame : Spark_Bits.Byte_Array;
      ICAO  : out ICAO_Address;
      Ok    : out Boolean)
   with
     Pre => Frame'Length = Short_Frame_Bytes
            or else Frame'Length = Long_Frame_Bytes;

   procedure Get_Type_Code
     (Frame : Spark_Bits.Byte_Array;
      TC    : out Type_Code;
      Ok    : out Boolean)
   with
     Pre => Frame'Length = Long_Frame_Bytes;

   procedure Validate_Squitter
     (Frame : Spark_Bits.Byte_Array;
      Ok    : out Boolean)
   with
     Pre => Frame'Length = Short_Frame_Bytes
            or else Frame'Length = Long_Frame_Bytes;

   procedure Validate_Addressed
     (Frame   : Spark_Bits.Byte_Array;
      Address : ICAO_Address;
      Ok      : out Boolean)
   with
     Pre => Frame'Length = Short_Frame_Bytes
            or else Frame'Length = Long_Frame_Bytes;

   --  Self-validating frames (DF17/18, DF11 with II=0) can reach Ok=True
   --  here. Addressed replies (DF0/4/5/20/21) never reach Ok=True here:
   --  authenticating them needs the expected address via Validate_Addressed,
   --  because the address travels XORed into the parity, not in the clear.
   procedure Decode_Frame
     (Frame : Spark_Bits.Byte_Array;
      Info  : out Frame_Info)
   with
     Pre => Frame'Length = Short_Frame_Bytes
            or else Frame'Length = Long_Frame_Bytes;

end ADSB_Spot.Decoder;
