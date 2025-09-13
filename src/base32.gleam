import gleam/bit_array
import gleam/int
import gleam/list
import gleam/result
import gleam/string

/// Encode binary data to Base32 string according to RFC 4648
pub fn base32_encode(input: BitArray, padding: Bool) -> String {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
  let encoded = encode_internal(input, alphabet, "")
  case padding {
    True -> encoded
    False -> string.replace(encoded, "=", "")
  }
}

/// Decode a Base32 string to binary data according to RFC 4648
pub fn base32_decode(encoded: String) -> Result(BitArray, Nil) {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
  let cleaned = string.replace(encoded, "=", "")
  // Remove padding

  case validate_base32_string(cleaned, alphabet) {
    False -> Error(Nil)
    True -> decode_internal(cleaned, alphabet, <<>>)
  }
}

/// Legacy function for backward compatibility
/// **Deprecated:** Please use `base32_encode` instead
@external(erlang, "base32_ffi", "encode32")
pub fn encode(input: BitArray) -> String

fn encode_internal(input: BitArray, alphabet: String, acc: String) -> String {
  case bit_array.byte_size(input) {
    0 -> acc
    _ -> {
      // Take up to 5 bytes (40 bits) at a time
      let chunk_size = int.min(5, bit_array.byte_size(input))
      case bit_array.slice(input, 0, chunk_size) {
        Ok(chunk) -> {
          let remaining = case
            bit_array.slice(
              input,
              chunk_size,
              bit_array.byte_size(input) - chunk_size,
            )
          {
            Ok(rest) -> rest
            Error(_) -> <<>>
          }
          let encoded_chunk = encode_chunk(chunk, alphabet)
          encode_internal(remaining, alphabet, acc <> encoded_chunk)
        }
        Error(_) -> acc
      }
    }
  }
}

fn encode_chunk(chunk: BitArray, alphabet: String) -> String {
  let byte_size = bit_array.byte_size(chunk)
  case byte_size {
    0 -> ""
    1 -> encode_1_byte(chunk, alphabet)
    2 -> encode_2_bytes(chunk, alphabet)
    3 -> encode_3_bytes(chunk, alphabet)
    4 -> encode_4_bytes(chunk, alphabet)
    5 -> encode_5_bytes(chunk, alphabet)
    _ -> ""
  }
}

// Encode 1 byte (8 bits) -> 2 base32 chars + 6 padding
fn encode_1_byte(chunk: BitArray, alphabet: String) -> String {
  case chunk {
    <<a:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index(alphabet)
      let c2 =
        int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2)
        |> char_at_index(alphabet)
      c1 <> c2 <> "======"
    }
    _ -> ""
  }
}

// Encode 2 bytes (16 bits) -> 4 base32 chars + 4 padding
fn encode_2_bytes(chunk: BitArray, alphabet: String) -> String {
  case chunk {
    <<a:int, b:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index(alphabet)
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index(alphabet)
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index(alphabet)
      let c4 =
        int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4)
        |> char_at_index(alphabet)
      c1 <> c2 <> c3 <> c4 <> "===="
    }
    _ -> ""
  }
}

// Encode 3 bytes (24 bits) -> 5 base32 chars + 3 padding
fn encode_3_bytes(chunk: BitArray, alphabet: String) -> String {
  case chunk {
    <<a:int, b:int, c:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index(alphabet)
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index(alphabet)
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index(alphabet)
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index(alphabet)
      let c5 =
        int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1)
        |> char_at_index(alphabet)
      c1 <> c2 <> c3 <> c4 <> c5 <> "==="
    }
    _ -> ""
  }
}

// Encode 4 bytes (32 bits) -> 7 base32 chars + 1 padding
fn encode_4_bytes(chunk: BitArray, alphabet: String) -> String {
  case chunk {
    <<a:int, b:int, c:int, d:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index(alphabet)
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index(alphabet)
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index(alphabet)
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index(alphabet)
      let c5 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1),
          int.bitwise_shift_right(d, 7),
        )
        |> char_at_index(alphabet)
      let c6 =
        int.bitwise_shift_right(int.bitwise_and(d, 0x7C), 2)
        |> char_at_index(alphabet)
      let c7 =
        int.bitwise_shift_left(int.bitwise_and(d, 0x03), 3)
        |> char_at_index(alphabet)
      c1 <> c2 <> c3 <> c4 <> c5 <> c6 <> c7 <> "="
    }
    _ -> ""
  }
}

// Encode 5 bytes (40 bits) -> 8 base32 chars (no padding)
fn encode_5_bytes(chunk: BitArray, alphabet: String) -> String {
  case chunk {
    <<a:int, b:int, c:int, d:int, e:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index(alphabet)
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index(alphabet)
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index(alphabet)
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index(alphabet)
      let c5 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1),
          int.bitwise_shift_right(d, 7),
        )
        |> char_at_index(alphabet)
      let c6 =
        int.bitwise_shift_right(int.bitwise_and(d, 0x7C), 2)
        |> char_at_index(alphabet)
      let c7 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(d, 0x03), 3),
          int.bitwise_shift_right(e, 5),
        )
        |> char_at_index(alphabet)
      let c8 = int.bitwise_and(e, 0x1F) |> char_at_index(alphabet)
      c1 <> c2 <> c3 <> c4 <> c5 <> c6 <> c7 <> c8
    }
    _ -> ""
  }
}

// Get base32 character from alphabet by index (0-31)
fn char_at_index(index: Int, alphabet: String) -> String {
  case index >= 0 && index <= 31 {
    True -> {
      alphabet
      |> string.to_graphemes()
      |> list.drop(index)
      |> list.first()
      |> result.unwrap("")
    }
    False -> ""
  }
}

// Validate that a string contains only valid base32 characters
fn validate_base32_string(input: String, alphabet: String) -> Bool {
  input
  |> string.to_graphemes()
  |> list.all(fn(char) { string.contains(alphabet, char) })
}

// Get index of character in alphabet (returns -1 if not found)
fn char_to_index(char: String, alphabet: String) -> Int {
  alphabet
  |> string.to_graphemes()
  |> list.index_map(fn(c, i) { #(c, i) })
  |> list.find(fn(tuple) {
    let #(c, _i) = tuple
    c == char
  })
  |> result.map(fn(tuple) {
    let #(_c, i) = tuple
    i
  })
  |> result.unwrap(-1)
}

// Decode base32 string to binary data
fn decode_internal(
  input: String,
  alphabet: String,
  acc: BitArray,
) -> Result(BitArray, Nil) {
  case string.length(input) {
    0 -> Ok(acc)
    _ -> {
      // Take up to 8 characters (40 bits) at a time
      let chunk_size = int.min(8, string.length(input))
      let chunk = string.slice(input, 0, chunk_size)
      let remaining = string.drop_start(input, chunk_size)

      case decode_chunk(chunk, alphabet) {
        Ok(decoded_chunk) -> {
          let new_acc = bit_array.append(acc, decoded_chunk)
          decode_internal(remaining, alphabet, new_acc)
        }
        Error(_) -> Error(Nil)
      }
    }
  }
}

// Decode a chunk of 8 base32 characters to binary
fn decode_chunk(chunk: String, alphabet: String) -> Result(BitArray, Nil) {
  let chars = string.to_graphemes(chunk)
  let indices = list.map(chars, fn(char) { char_to_index(char, alphabet) })

  // Check if any character was invalid
  case list.any(indices, fn(index) { index == -1 }) {
    True -> Error(Nil)
    False -> Ok(decode_indices_to_bits(indices))
  }
}

// Convert list of indices to binary data
fn decode_indices_to_bits(indices: List(Int)) -> BitArray {
  case indices {
    // 2 chars = 1 byte
    [a, b] -> <<
      int.bitwise_or(
        int.bitwise_shift_left(a, 3),
        int.bitwise_shift_right(b, 2),
      ):int,
    >>
    // 4 chars = 2 bytes  
    [a, b, c, d] -> <<
      int.bitwise_or(
        int.bitwise_shift_left(a, 3),
        int.bitwise_shift_right(b, 2),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(b, 0x03), 6),
        int.bitwise_or(
          int.bitwise_shift_left(c, 1),
          int.bitwise_shift_right(d, 4),
        ),
      ):int,
    >>
    // 5 chars = 3 bytes
    [a, b, c, d, e] -> <<
      int.bitwise_or(
        int.bitwise_shift_left(a, 3),
        int.bitwise_shift_right(b, 2),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(b, 0x03), 6),
        int.bitwise_or(
          int.bitwise_shift_left(c, 1),
          int.bitwise_shift_right(d, 4),
        ),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(d, 0x0F), 4),
        int.bitwise_shift_right(e, 1),
      ):int,
    >>
    // 7 chars = 4 bytes
    [a, b, c, d, e, f, g] -> <<
      int.bitwise_or(
        int.bitwise_shift_left(a, 3),
        int.bitwise_shift_right(b, 2),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(b, 0x03), 6),
        int.bitwise_or(
          int.bitwise_shift_left(c, 1),
          int.bitwise_shift_right(d, 4),
        ),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(d, 0x0F), 4),
        int.bitwise_shift_right(e, 1),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(e, 0x01), 7),
        int.bitwise_or(
          int.bitwise_shift_left(f, 2),
          int.bitwise_shift_right(g, 3),
        ),
      ):int,
    >>
    // 8 chars = 5 bytes (full chunk)
    [a, b, c, d, e, f, g, h] -> <<
      int.bitwise_or(
        int.bitwise_shift_left(a, 3),
        int.bitwise_shift_right(b, 2),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(b, 0x03), 6),
        int.bitwise_or(
          int.bitwise_shift_left(c, 1),
          int.bitwise_shift_right(d, 4),
        ),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(d, 0x0F), 4),
        int.bitwise_shift_right(e, 1),
      ):int,
      int.bitwise_or(
        int.bitwise_shift_left(int.bitwise_and(e, 0x01), 7),
        int.bitwise_or(
          int.bitwise_shift_left(f, 2),
          int.bitwise_shift_right(g, 3),
        ),
      ):int,
      int.bitwise_or(int.bitwise_shift_left(int.bitwise_and(g, 0x07), 5), h):int,
    >>
    _ -> <<>>
  }
}
