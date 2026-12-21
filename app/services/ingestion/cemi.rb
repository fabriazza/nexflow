module Ingestion
  # Encodes/decodes KNX cEMI L_Data frames for group communication.
  module Cemi
    class Error < StandardError; end

    L_DATA_IND = 0x29
    OPCODE_RESPONSE = 1
    OPCODE_WRITE = 2

    module_function

    def parse_group_address(address)
      parts = address.to_s.split("/").map(&:to_i)
      case parts.length
      when 3
        ((parts[0] & 0x1F) << 11) | ((parts[1] & 0x07) << 8) | (parts[2] & 0xFF)
      when 2
        ((parts[0] & 0x1F) << 11) | (parts[1] & 0x07FF)
      else
        raise Error, "invalid group address #{address.inspect}"
      end
    end

    def format_group_address(value)
      "#{(value >> 11) & 0x1F}/#{(value >> 8) & 0x07}/#{value & 0xFF}"
    end

    # L_Data.req with GroupValueRead APDU
    def read_frame(address)
      dst = parse_group_address(address)
      bytes = [
        0x11, 0x00, 0xBC, 0xE0,
        0x00, 0x00,
        (dst >> 8) & 0xFF, dst & 0xFF,
        0x01,
        0x00, 0x00
      ]
      bytes.pack("C*")
    end

    # Parses an L_Data.ind cEMI frame into { address:, opcode:, data: [bytes] }
    def parse(frame)
      bytes = frame.bytes
      return nil if bytes.size < 9
      return nil unless bytes[0] == L_DATA_IND

      dst = (bytes[6] << 8) | bytes[7]
      data_length = bytes[8]
      apdu = bytes[9, data_length + 1]
      return nil if apdu.nil? || apdu.size < 2

      control = apdu[1]
      opcode = control >> 6
      data = if data_length <= 1
        [ control & 0x3F ]
      else
        apdu[2..] || []
      end

      {
        address: format_group_address(dst),
        opcode: opcode,
        data: data
      }
    end
  end
end
