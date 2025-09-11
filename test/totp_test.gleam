import gleam/bit_array
import gleam/crypto
import gleam/list
import gleam/string
import gleeunit
import gleeunit/should
import totp

pub fn main() -> Nil {
  gleeunit.main()
}

// Test secret generation
pub fn secret_generation_test() {
  let secret = totp.secret()
  bit_array.byte_size(secret) |> should.equal(20)

  // Ensure different secrets are generated
  let secret2 = totp.secret()
  should.not_equal(secret, secret2)
}

// Test default options
pub fn default_options_test() {
  let options = totp.default_options()
  options.digits |> should.equal(6)
  options.window |> should.equal(30)
  options.tolerance |> should.equal(1)
  should.equal(options.hash_function, crypto.Sha1)
}

// Test code generation
pub fn verification_code_test() {
  let secret = totp.secret()
  let code_result = totp.verification_code(secret)

  should.be_ok(code_result)
  case code_result {
    Ok(code) -> {
      string.length(code) |> should.equal(6)
      // Code should be all digits
      should.be_true(is_all_digits(code))
    }
    Error(_) -> should.fail()
  }
}

// Test code validation
pub fn code_validation_test() {
  let secret = totp.secret()
  case totp.verification_code(secret) {
    Ok(code) -> {
      // Valid code should return true
      totp.valid(secret, code) |> should.be_true()

      // Invalid code should return false
      totp.valid(secret, "000000") |> should.be_false()
      totp.valid(secret, "invalid") |> should.be_false()
    }
    Error(_) -> should.fail()
  }
}

// Test custom options
pub fn custom_options_test() {
  let secret = totp.secret()
  let custom_options =
    totp.TotpOptions(
      digits: 8,
      window: 60,
      hash_function: crypto.Sha256,
      tolerance: 2,
    )

  case totp.verification_code_with_options(secret, custom_options) {
    Ok(code) -> {
      string.length(code) |> should.equal(8)
      should.be_true(is_all_digits(code))

      // Should validate with same options
      totp.valid_with_options(secret, code, custom_options) |> should.be_true()
    }
    Error(_) -> should.fail()
  }
}

// Test invalid options
pub fn invalid_options_test() {
  let secret = totp.secret()

  // Invalid digits count (too low)
  let invalid_options1 =
    totp.TotpOptions(
      digits: 3,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  case totp.verification_code_with_options(secret, invalid_options1) {
    Error(totp.InvalidDigitsCount) -> should.be_true(True)
    _ -> should.fail()
  }

  // Invalid digits count (too high)
  let invalid_options2 =
    totp.TotpOptions(
      digits: 11,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  case totp.verification_code_with_options(secret, invalid_options2) {
    Error(totp.InvalidDigitsCount) -> should.be_true(True)
    _ -> should.fail()
  }

  // Invalid time window
  let invalid_options3 =
    totp.TotpOptions(
      digits: 6,
      window: 0,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  case totp.verification_code_with_options(secret, invalid_options3) {
    Error(totp.InvalidTimeWindow) -> should.be_true(True)
    _ -> should.fail()
  }
}

// Test unsupported hash algorithm
pub fn unsupported_hash_algorithm_test() {
  let secret = totp.secret()

  // MD5 is not supported for TOTP
  let unsupported_options =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Md5,
      tolerance: 1,
    )

  case totp.verification_code_with_options(secret, unsupported_options) {
    Error(totp.UnsupportedHashAlgorithm(crypto.Md5)) -> should.be_true(True)
    _ -> should.fail()
  }
}

// Test otpauth URI generation
pub fn otpauth_uri_test() {
  let secret = <<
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
  let uri = totp.otpauth_uri("user@example.com", secret)

  // Should start with otpauth://totp/
  should.be_true(string.starts_with(uri, "otpauth://totp/"))

  // Should contain the label
  should.be_true(string.contains(uri, "user"))

  // Should contain secret parameter
  should.be_true(string.contains(uri, "secret="))

  // Should contain default parameters
  should.be_true(string.contains(uri, "digits=6"))
  should.be_true(string.contains(uri, "period=30"))
  should.be_true(string.contains(uri, "algorithm=SHA1"))
}

// Test otpauth URI with custom options and issuer
pub fn otpauth_uri_with_options_test() {
  let secret = totp.secret()
  let custom_options =
    totp.TotpOptions(
      digits: 8,
      window: 60,
      hash_function: crypto.Sha256,
      tolerance: 1,
    )

  let uri =
    totp.otpauth_uri_with_options(
      "test@example.com",
      secret,
      custom_options,
      "MyApp",
    )

  should.be_true(string.starts_with(uri, "otpauth://totp/"))
  should.be_true(string.contains(uri, "digits=8"))
  should.be_true(string.contains(uri, "period=60"))
  should.be_true(string.contains(uri, "algorithm=SHA256"))
  should.be_true(string.contains(uri, "issuer=MyApp"))
}

// Test different hash functions
pub fn hash_functions_test() {
  let secret = totp.secret()

  let sha1_options =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  let sha256_options =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Sha256,
      tolerance: 1,
    )

  let sha512_options =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Sha512,
      tolerance: 1,
    )

  // All should generate valid codes
  should.be_ok(totp.verification_code_with_options(secret, sha1_options))
  should.be_ok(totp.verification_code_with_options(secret, sha256_options))
  should.be_ok(totp.verification_code_with_options(secret, sha512_options))
}

// Test code formatting with leading zeros
pub fn code_formatting_test() {
  // This test uses a known secret and time to ensure consistent formatting
  // In practice, you'd use test vectors from RFC 6238
  let secret = totp.secret()

  // Test with different digit counts
  let digits_4 =
    totp.TotpOptions(
      digits: 4,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  let digits_8 =
    totp.TotpOptions(
      digits: 8,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 1,
    )

  case totp.verification_code_with_options(secret, digits_4) {
    Ok(code) -> string.length(code) |> should.equal(4)
    Error(_) -> should.fail()
  }

  case totp.verification_code_with_options(secret, digits_8) {
    Ok(code) -> string.length(code) |> should.equal(8)
    Error(_) -> should.fail()
  }
}

// Helper function to check if string contains only digits
fn is_all_digits(input: String) -> Bool {
  input
  |> string.to_graphemes()
  |> list.all(fn(char) {
    case char {
      "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" -> True
      _ -> False
    }
  })
}

// Test tolerance window
pub fn tolerance_test() {
  let secret = totp.secret()
  let options_low_tolerance =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 0,
      // Only current window
    )

  let options_high_tolerance =
    totp.TotpOptions(
      digits: 6,
      window: 30,
      hash_function: crypto.Sha1,
      tolerance: 5,
      // Check 5 windows in each direction
    )

  case totp.verification_code_with_options(secret, options_low_tolerance) {
    Ok(code) -> {
      // Should validate with low tolerance
      totp.valid_with_options(secret, code, options_low_tolerance)
      |> should.be_true()

      // Should also validate with high tolerance
      totp.valid_with_options(secret, code, options_high_tolerance)
      |> should.be_true()
    }
    Error(_) -> should.fail()
  }
}

// Test convenience functions for creating options
pub fn convenience_options_test() {
  let sha1_opts = totp.options_sha1(8, 60, 2)
  sha1_opts.digits |> should.equal(8)
  sha1_opts.window |> should.equal(60)
  sha1_opts.tolerance |> should.equal(2)
  should.equal(sha1_opts.hash_function, crypto.Sha1)

  let sha256_opts = totp.options_sha256(6, 30, 1)
  should.equal(sha256_opts.hash_function, crypto.Sha256)

  let sha512_opts = totp.options_sha512(4, 15, 0)
  should.equal(sha512_opts.hash_function, crypto.Sha512)
}
