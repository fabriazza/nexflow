module Ingestion
  module DptDecoder
    class Error < StandardError; end

    module_function

    def decode(bytes, dpt)
      bytes = Array(bytes)
      raise Error, "empty DPT payload" if bytes.empty?

      main = dpt.to_s.split(".").first
      case main
      when "1"
        bytes.last.to_i & 0x01
      when "5"
        bytes.last.to_i
      when "9"
        decode_2byte_float(bytes)
      when "12"
        (bytes[-2].to_i << 8) | bytes[-1].to_i
      when "13"
        decode_4byte_signed(bytes)
      when "14"
        decode_4byte_float(bytes)
      else
        raise Error, "unsupported DPT #{dpt}"
      end
    end

    def decode_2byte_float(bytes)
      raw = ((bytes[-2].to_i & 0xFF) << 8) | (bytes[-1].to_i & 0xFF)
      sign = (raw & 0x8000).zero? ? 1 : -1
      exponent = (raw >> 11) & 0x0F
      mantissa = raw & 0x07FF
      (sign * 0.01 * mantissa * (2**exponent)).round(4)
    end

    def decode_4byte_signed(bytes)
      value = bytes[-4, 4].map { |b| b & 0xFF }.reduce(0) { |acc, b| (acc << 8) | b }
      value -= 0x1_0000_0000 if value >= 0x8000_0000
      value
    end

    def decode_4byte_float(bytes)
      bytes[-4, 4].pack("C4").unpack1("g").round(4)
    end
  end
end
