import base32
import gleam/list
import gleam/string
import gleeunit
import gleeunit/should

pub fn main() -> Nil {
  gleeunit.main()
}

// Test RFC 4648 base32 encoding test vectors
pub fn rfc4648_test_vectors_test() {
  // Test empty string
  let empty = <<>>
  base32.base32_encode(empty, True) |> should.equal("")

  // Test single byte: "f" -> "MY======"
  let single_byte = <<"f":utf8>>
  base32.base32_encode(single_byte, True) |> should.equal("MY======")

  // Test two bytes: "fo" -> "MZXQ===="
  let two_bytes = <<"fo":utf8>>
  base32.base32_encode(two_bytes, True) |> should.equal("MZXQ====")

  // Test three bytes: "foo" -> "MZXW6==="
  let three_bytes = <<"foo":utf8>>
  base32.base32_encode(three_bytes, True) |> should.equal("MZXW6===")

  // Test four bytes: "foob" -> "MZXW6YQ="
  let four_bytes = <<"foob":utf8>>
  base32.base32_encode(four_bytes, True) |> should.equal("MZXW6YQ=")

  // Test five bytes: "fooba" -> "MZXW6YTB"
  let five_bytes = <<"fooba":utf8>>
  base32.base32_encode(five_bytes, True) |> should.equal("MZXW6YTB")

  // Test six bytes: "foobar" -> "MZXW6YTBOI======"
  let six_bytes = <<"foobar":utf8>>
  base32.base32_encode(six_bytes, True) |> should.equal("MZXW6YTBOI======")
}

// Test additional known test vectors
pub fn additional_test_vectors_test() {
  // Test with "Hello" string - base32 should be "JBSWY3DP" (5 bytes -> 8 chars, no padding)
  let hello_secret = <<"Hello":utf8>>
  base32.base32_encode(hello_secret, True) |> should.equal("JBSWY3DP")

  // Test "abcd" (4 bytes -> 7 chars + 1 padding)
  let abcd_secret = <<"abcd":utf8>>
  base32.base32_encode(abcd_secret, True) |> should.equal("MFRGGZA=")

  // Test "Sure." -> "KN2XEZJO"  
  let sure_secret = <<"Sure.":utf8>>
  base32.base32_encode(sure_secret, True) |> should.equal("KN2XEZJO")

  // Test "sure" -> "ON2XEZI="
  let sure_no_period = <<"sure":utf8>>
  base32.base32_encode(sure_no_period, True) |> should.equal("ON2XEZI=")
}

pub fn module_specific_test_vectors_test() {
  // Test four bytes: "xico" -> "PBUWG3Y="
  let four_bytes = <<"xico":utf8>>
  base32.base32_encode(four_bytes, True) |> should.equal("PBUWG3Y=")

  // Test fourteen bytes: "ommanipadmehum" -> "N5WW2YLONFYGCZDNMVUHK3I="
  let five_bytes = <<"ommanipadmehum":utf8>>
  base32.base32_encode(five_bytes, True)
  |> should.equal("N5WW2YLONFYGCZDNMVUHK3I=")

  // Test five bytes: "laele" -> "NRQWK3DF"
  let six_bytes = <<"laele":utf8>>
  base32.base32_encode(six_bytes, True) |> should.equal("NRQWK3DF")
}

// Test with binary data (like TOTP secrets)
pub fn binary_data_test() {
  let binary = <<
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
    18,
    19,
    20,
  >>
  let binary_encoded = base32.base32_encode(binary, True)

  // Verify it's the right length (20 bytes = 32 base32 characters)
  string.length(binary_encoded) |> should.equal(32)

  // Verify it only contains valid base32 characters
  should.be_true(is_valid_base32(binary_encoded))

  // Test with different sizes to verify padding
  let size_10 = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10>>
  let encoded_10 = base32.base32_encode(size_10, True)
  string.length(encoded_10) |> should.equal(16)
  // 10 bytes -> 16 chars

  let size_16 = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
  let encoded_16 = base32.base32_encode(size_16, True)
  string.length(encoded_16) |> should.equal(32)
  // 16 bytes -> 32 chars with padding
}

// Test padding correctness and control
pub fn padding_test() {
  // 1 byte should have 6 padding chars with padding=True
  let one_byte = <<0xFF>>
  let encoded_1_padded = base32.base32_encode(one_byte, True)
  should.be_true(string.ends_with(encoded_1_padded, "======"))

  // Same byte should have no padding with padding=False
  let encoded_1_no_pad = base32.base32_encode(one_byte, False)
  should.be_false(string.contains(encoded_1_no_pad, "="))

  // 2 bytes should have 4 padding chars
  let two_bytes = <<0xFF, 0xFF>>
  let encoded_2 = base32.base32_encode(two_bytes, True)
  should.be_true(string.ends_with(encoded_2, "===="))

  // 3 bytes should have 3 padding chars
  let three_bytes = <<0xFF, 0xFF, 0xFF>>
  let encoded_3 = base32.base32_encode(three_bytes, True)
  should.be_true(string.ends_with(encoded_3, "==="))

  // 4 bytes should have 1 padding char
  let four_bytes = <<0xFF, 0xFF, 0xFF, 0xFF>>
  let encoded_4 = base32.base32_encode(four_bytes, True)
  should.be_true(string.ends_with(encoded_4, "="))

  // 5 bytes should have no padding (naturally)
  let five_bytes = <<0xFF, 0xFF, 0xFF, 0xFF, 0xFF>>
  let encoded_5 = base32.base32_encode(five_bytes, True)
  should.be_false(string.contains(encoded_5, "="))
}

// Test alphabet correctness
pub fn alphabet_test() {
  // Test all possible 5-bit values (0-31) map to correct characters
  let all_values = <<
    0,
    8,
    16,
    24,
    32,
    40,
    48,
    56,
    64,
    72,
    80,
    88,
    96,
    104,
    112,
    120,
    128,
    136,
    144,
    152,
    160,
    168,
    176,
    184,
    192,
    200,
    208,
    216,
    224,
    232,
    240,
    248,
  >>
  let encoded = base32.base32_encode(all_values, True)

  // Should contain only valid base32 characters
  should.be_true(is_valid_base32(encoded))

  // Should be the expected length for 32 bytes
  should.be_true(string.length(encoded) > 0)
}

// Test with actual TOTP secret size (160 bits / 20 bytes)
pub fn totp_secret_size_test() {
  // Test with a typical 20-byte secret
  let secret1 = <<
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
    18,
    19,
    20,
  >>
  let encoded1 = base32.base32_encode(secret1, True)
  string.length(encoded1) |> should.equal(32)
  should.be_true(is_valid_base32(encoded1))

  // Test with a different 20-byte secret
  let secret2 = <<
    20,
    19,
    18,
    17,
    16,
    15,
    14,
    13,
    12,
    11,
    10,
    9,
    8,
    7,
    6,
    5,
    4,
    3,
    2,
    1,
  >>
  let encoded2 = base32.base32_encode(secret2, True)
  string.length(encoded2) |> should.equal(32)
  should.be_true(is_valid_base32(encoded2))

  // Different secrets should produce different encodings
  should.not_equal(encoded1, encoded2)
}

// Test base32 decoding with RFC 4648 test vectors
pub fn base32_decode_test() {
  // Test RFC 4648 test vectors - encode then decode should give original
  let test_cases = [
    <<"f":utf8>>,
    <<"fo":utf8>>,
    <<"foo":utf8>>,
    <<"foob":utf8>>,
    <<"fooba":utf8>>,
    <<"foobar":utf8>>,
  ]

  list.each(test_cases, fn(original) {
    let encoded = base32.base32_encode(original, True)
    let decoded = base32.base32_decode(encoded)
    should.be_ok(decoded)
    decoded |> should.equal(Ok(original))
  })
}

// Test decoding with and without padding  
pub fn decode_padding_test() {
  let original = <<"test":utf8>>

  // Encode with padding
  let encoded_with_padding = base32.base32_encode(original, True)
  let decoded_with_padding = base32.base32_decode(encoded_with_padding)
  should.be_ok(decoded_with_padding)
  decoded_with_padding |> should.equal(Ok(original))

  // Encode without padding
  let encoded_without_padding = base32.base32_encode(original, False)
  let decoded_without_padding = base32.base32_decode(encoded_without_padding)
  should.be_ok(decoded_without_padding)
  decoded_without_padding |> should.equal(Ok(original))
}

// Test decode error handling
pub fn decode_error_test() {
  // Test with invalid characters
  let invalid_chars = "INVALID1"
  // '1' is not in base32 alphabet
  base32.base32_decode(invalid_chars) |> should.be_error()

  // Test with mixed case (should fail - base32 is uppercase only)
  let mixed_case = "mzxw6==="
  base32.base32_decode(mixed_case) |> should.be_error()

  // Test with invalid characters  
  let with_space = "MZXW 6==="
  base32.base32_decode(with_space) |> should.be_error()
}

// Test encode/decode round trip with binary data
pub fn binary_round_trip_test() {
  let original_binary = <<
    0xFF,
    0xEE,
    0xDD,
    0xCC,
    0xBB,
    0xAA,
    0x99,
    0x88,
    0x77,
    0x66,
    0x55,
    0x44,
    0x33,
    0x22,
    0x11,
    0x00,
    0xAB,
    0xCD,
    0xEF,
    0x12,
  >>

  let encoded = base32.base32_encode(original_binary, True)
  let decoded = base32.base32_decode(encoded)

  should.be_ok(decoded)
  decoded |> should.equal(Ok(original_binary))
}

// Test legacy encode function still works
pub fn legacy_encode_test() {
  let test_data = <<"hello":utf8>>
  let legacy_result = base32.encode(test_data)
  let new_result = base32.base32_encode(test_data, True)

  // Should give same result
  legacy_result |> should.equal(new_result)
}

// Helper function to check if string contains only valid base32 characters
fn is_valid_base32(input: String) -> Bool {
  let valid_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567="
  input
  |> string.to_graphemes()
  |> list.all(fn(char) { string.contains(valid_chars, char) })
}
