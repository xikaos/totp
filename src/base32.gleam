import gleam/bit_array
import gleam/int
import gleam/list
import gleam/result
import gleam/string

// Precomputed alphabet and helpers to avoid repeated allocations
let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
let alphabet_graphemes = string.to_graphemes(alphabet)
let alphabet_tuples = alphabet_graphemes |> list.index_map(fn(c, i) { #(c, i) })

/// Encode binary data to Base32 string according to RFC 4648
pub fn base32_encode(input: BitArray, padding: Bool) -> String {
  let encoded = encode_internal(input, "")
  case padding {
    True -> encoded
    False -> string.replace(encoded, "=", "")
  }
}

/// Decode a Base32 string to binary data according to RFC 4648
pub fn base32_decode(encoded: String) -> Result(BitArray, Nil) {
  let cleaned = string.replace(encoded, "=", "")
  // Remove padding

  case validate_base32_string(cleaned) {
    False -> Error(Nil)
    True -> decode_internal(cleaned, <<>>)
  }
}

/// Legacy function for backward compatibility
/// **Deprecated:** Please use `base32_encode` instead
pub fn encode(input: BitArray) -> String {
  base32_encode(input, True)
}

fn encode_internal(input: BitArray, acc: String) -> String {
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
            ) {
            Ok(rest) -> rest
            Error(_) -> <<>>
          }
          let encoded_chunk = encode_chunk(chunk)
          encode_internal(remaining, acc <> encoded_chunk)
        }
        Error(_) -> acc
      }
    }
  }
}

fn encode_chunk(chunk: BitArray) -> String {
  let byte_size = bit_array.byte_size(chunk)
  case byte_size {
    0 -> ""
    1 -> encode_1_byte(chunk)
    2 -> encode_2_bytes(chunk)
    3 -> encode_3_bytes(chunk)
    4 -> encode_4_bytes(chunk)
    5 -> encode_5_bytes(chunk)
    _ -> ""
  }
}

// Encode 1 byte (8 bits) -> 2 base32 chars + 6 padding
fn encode_1_byte(chunk: BitArray) -> String {
  case chunk {
    <<a:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index
      let c2 =
        int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2)
        |> char_at_index
      c1 <> c2 <> "======"
    }
    _ -> ""
  }
}

// Encode 2 bytes (16 bits) -> 4 base32 chars + 4 padding
fn encode_2_bytes(chunk: BitArray) -> String {
  case chunk {
    <<a:int, b:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index
      let c4 =
        int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4)
        |> char_at_index
      c1 <> c2 <> c3 <> c4 <> "===="
    }
    _ -> ""
  }
}

// Encode 3 bytes (24 bits) -> 5 base32 chars + 3 padding
fn encode_3_bytes(chunk: BitArray) -> String {
  case chunk {
    <<a:int, b:int, c:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index
      let c5 =
        int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1)
        |> char_at_index
      c1 <> c2 <> c3 <> c4 <> c5 <> "==="
    }
    _ -> ""
  }
}

// Encode 4 bytes (32 bits) -> 7 base32 chars + 1 padding
fn encode_4_bytes(chunk: BitArray) -> String {
  case chunk {
    <<a:int, b:int, c:int, d:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index
      let c5 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1),
          int.bitwise_shift_right(d, 7),
        )
        |> char_at_index
      let c6 =
        int.bitwise_shift_right(int.bitwise_and(d, 0x7C), 2)
        |> char_at_index
      let c7 =
        int.bitwise_shift_left(int.bitwise_and(d, 0x03), 3)
        |> char_at_index
      c1 <> c2 <> c3 <> c4 <> c5 <> c6 <> c7 <> "="
    }
    _ -> ""
  }
}

// Encode 5 bytes (40 bits) -> 8 base32 chars (no padding)
fn encode_5_bytes(chunk: BitArray) -> String {
  case chunk {
    <<a:int, b:int, c:int, d:int, e:int>> -> {
      let c1 = int.bitwise_shift_right(a, 3) |> char_at_index
      let c2 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(a, 0x07), 2),
          int.bitwise_shift_right(b, 6),
        )
        |> char_at_index
      let c3 =
        int.bitwise_shift_right(int.bitwise_and(b, 0x3E), 1)
        |> char_at_index
      let c4 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(b, 0x01), 4),
          int.bitwise_shift_right(c, 4),
        )
        |> char_at_index
      let c5 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(c, 0x0F), 1),
          int.bitwise_shift_right(d, 7),
        )
        |> char_at_index
      let c6 =
        int.bitwise_shift_right(int.bitwise_and(d, 0x7C), 2)
        |> char_at_index
      let c7 =
        int.bitwise_or(
          int.bitwise_shift_left(int.bitwise_and(d, 0x03), 3),
          int.bitwise_shift_right(e, 5),
        )
        |> char_at_index
      let c8 = int.bitwise_and(e, 0x1F) |> char_at_index
      c1 <> c2 <> c3 <> c4 <> c5 <> c6 <> c7 <> c8
    }
    _ -> ""
  }
}

// Get base32 character from alphabet by index (0-31)
fn char_at_index(index: Int) -> String {
  case index >= 0 && index <= 31 {
    True -> {
      alphabet_graphemes
      |> list.drop(index)
      |> list.first()
      |> result.unwrap("")
    }
    False -> ""
  }
}

// Validate that a string contains only valid base32 characters
fn validate_base32_string(input: String) -> Bool {
  let chars = string.to_graphemes(input)
  list.all(chars, fn(char) { 
    // Use precomputed tuples to check membership without re-splitting the alphabet
    case list.find(alphabet_tuples, fn(tuple) { let #(c, _)=tuple; c == char }) {
      Ok(_) -> True
      Error(_) -> False
    }
  })
}

// Get index of character in alphabet (returns -1 if not found)
fn char_to_index(char: String) -> Int {
  alphabet_tuples
  |> list.find(fn(tuple) { let #(c, _)=tuple; c == char })
  |> result.map(fn(tuple) { let #(_c, i) = tuple; i })
  |> result.unwrap(-1)
}

// Decode base32 string to binary data
fn decode_internal(
  input: String,
  acc: BitArray,
) -> Result(BitArray, Nil) {
  case string.length(input) {
    0 -> Ok(acc)
    _ -> {
      // Take up to 8 characters (40 bits) at a time
      let chunk_size = int.min(8, string.length(input))
      let chunk = string.slice(input, 0, chunk_size)
      let remaining = string.drop_start(input, chunk_size)

      case decode_chunk(chunk) {
        Ok(decoded_chunk) -> {
          let new_acc = bit_array.append(acc, decoded_chunk)
          decode_internal(remaining, new_acc)
        }
        Error(_) -> Error(Nil)
      }
    }
  }
}

// Decode a chunk of 8 base32 characters to binary
fn decode_chunk(chunk: String) -> Result(BitArray, Nil) {
  let chars = string.to_graphemes(chunk)
  let indices = list.map(chars, fn(char) { char_to_index(char) })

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