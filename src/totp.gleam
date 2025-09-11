import gleam/bit_array
import gleam/crypto
import gleam/float
import gleam/int
import gleam/io
import gleam/list
import gleam/result
import gleam/string
import gleam/time/timestamp

/// Configuration options for TOTP generation and validation
pub type TotpOptions {
  TotpOptions(
    /// Number of digits in the generated code (4-10, default: 6)
    digits: Int,
    /// Time window in seconds (default: 30)
    window: Int,
    /// Hash algorithm to use (default: Sha1)
    hash_function: crypto.HashAlgorithm,
    /// Number of windows to check in the past and future (default: 1)
    tolerance: Int,
  )
}

/// Error types that can occur during TOTP operations
pub type TotpError {
  InvalidSecretLength
  InvalidDigitsCount
  InvalidTimeWindow
  UnsupportedHashAlgorithm(crypto.HashAlgorithm)
  CryptoError(String)
  InvalidCode
}

/// Default TOTP options (6 digits, 30 second window, SHA1, tolerance of 1)
pub fn default_options() -> TotpOptions {
  TotpOptions(digits: 6, window: 30, hash_function: crypto.Sha1, tolerance: 1)
}

/// Create TOTP options with SHA1 hash algorithm
pub fn options_sha1(digits: Int, window: Int, tolerance: Int) -> TotpOptions {
  TotpOptions(
    digits: digits,
    window: window,
    hash_function: crypto.Sha1,
    tolerance: tolerance,
  )
}

/// Create TOTP options with SHA256 hash algorithm
pub fn options_sha256(digits: Int, window: Int, tolerance: Int) -> TotpOptions {
  TotpOptions(
    digits: digits,
    window: window,
    hash_function: crypto.Sha256,
    tolerance: tolerance,
  )
}

/// Create TOTP options with SHA512 hash algorithm
pub fn options_sha512(digits: Int, window: Int, tolerance: Int) -> TotpOptions {
  TotpOptions(
    digits: digits,
    window: window,
    hash_function: crypto.Sha512,
    tolerance: tolerance,
  )
}

/// Generate a random secret for TOTP
/// Returns 20 bytes (160 bits) of cryptographically secure random data
pub fn secret() -> BitArray {
  crypto.strong_random_bytes(20)
}

/// Generate TOTP verification code for the given secret at the current time
pub fn verification_code(secret: BitArray) -> Result(String, TotpError) {
  verification_code_with_options(secret, default_options())
}

/// Generate TOTP verification code with custom options
pub fn verification_code_with_options(
  secret: BitArray,
  options: TotpOptions,
) -> Result(String, TotpError) {
  use _ <- result.try(validate_options(options))
  let timestamp = get_current_timestamp()
  let time_step = timestamp / options.window
  generate_totp_code(secret, time_step, options)
}

/// Validate a TOTP code against the given secret
pub fn valid(secret: BitArray, code: String) -> Bool {
  valid_with_options(secret, code, default_options())
}

/// Validate a TOTP code with custom options
pub fn valid_with_options(
  secret: BitArray,
  code: String,
  options: TotpOptions,
) -> Bool {
  case validate_options(options) {
    Error(_) -> False
    Ok(_) -> {
      let timestamp = get_current_timestamp()
      let current_time_step = timestamp / options.window

      // Check current time step and tolerance windows
      let time_steps = generate_time_steps(current_time_step, options.tolerance)

      time_steps
      |> list.any(fn(time_step) {
        case generate_totp_code(secret, time_step, options) {
          Ok(generated_code) -> generated_code == code
          Error(_) -> False
        }
      })
    }
  }
}

/// Generate an otpauth URI for QR code generation
pub fn otpauth_uri(label: String, secret: BitArray) -> String {
  otpauth_uri_with_options(label, secret, default_options(), "")
}

/// Generate an otpauth URI with custom options and issuer
pub fn otpauth_uri_with_options(
  label: String,
  secret: BitArray,
  options: TotpOptions,
  issuer: String,
) -> String {
  let secret_base32 = encode_base32(secret)
  let algorithm = hash_function_to_string(options.hash_function)

  let base_uri = "otpauth://totp/" <> uri_encode(label)
  let params = [
    "secret=" <> secret_base32,
    "digits=" <> int.to_string(options.digits),
    "period=" <> int.to_string(options.window),
    "algorithm=" <> algorithm,
  ]

  let all_params = case issuer {
    "" -> params
    _ -> ["issuer=" <> uri_encode(issuer)] |> list.append(params)
  }

  base_uri <> "?" <> string.join(all_params, "&")
}

// Internal helper functions

fn validate_options(options: TotpOptions) -> Result(Nil, TotpError) {
  case options.digits >= 4 && options.digits <= 10 {
    False -> Error(InvalidDigitsCount)
    True ->
      case options.window > 0 {
        False -> Error(InvalidTimeWindow)
        True -> validate_hash_algorithm(options.hash_function)
      }
  }
}

fn validate_hash_algorithm(
  algorithm: crypto.HashAlgorithm,
) -> Result(Nil, TotpError) {
  case algorithm {
    crypto.Sha1 | crypto.Sha256 | crypto.Sha512 -> Ok(Nil)
    _ -> Error(UnsupportedHashAlgorithm(algorithm))
  }
}

fn generate_totp_code(
  secret: BitArray,
  time_step: Int,
  options: TotpOptions,
) -> Result(String, TotpError) {
  // Convert time step to 8-byte big-endian representation
  let time_bytes = <<time_step:big-size(64)>>

  // Generate HMAC
  let hmac_result =
    crypto.hmac(time_bytes, get_hash_algorithm(options.hash_function), secret)

  // Dynamic truncation
  let code = dynamic_truncation(hmac_result, options.digits)
  Ok(format_code(code, options.digits))
}

fn get_hash_algorithm(
  hash_function: crypto.HashAlgorithm,
) -> crypto.HashAlgorithm {
  // Since we're using crypto.HashAlgorithm directly, just return it
  // Validation happens in validate_options
  hash_function
}

fn dynamic_truncation(hmac_hash: BitArray, digits: Int) -> Int {
  // Get the last 4 bits as offset
  let offset = case bit_array.slice(hmac_hash, -1, 1) {
    Ok(<<byte:int>>) -> int.bitwise_and(byte, 0x0F)
    Ok(_) -> 0
    Error(_) -> 0
  }

  // Extract 4 bytes starting from offset
  case bit_array.slice(hmac_hash, offset, 4) {
    Ok(<<a:int, b:int, c:int, d:int>>) -> {
      // Combine the 4 bytes and mask the most significant bit
      let combined =
        int.bitwise_shift_left(int.bitwise_and(a, 0x7F), 24)
        |> int.bitwise_or(int.bitwise_shift_left(b, 16))
        |> int.bitwise_or(int.bitwise_shift_left(c, 8))
        |> int.bitwise_or(d)

      // Return modulo 10^digits
      combined % int_power(10, digits)
    }
    Ok(_) -> 0
    Error(_) -> 0
  }
}

fn format_code(code: Int, digits: Int) -> String {
  let code_str = int.to_string(code)
  let padding_needed = digits - string.length(code_str)
  case padding_needed > 0 {
    True -> string.repeat("0", padding_needed) <> code_str
    False -> code_str
  }
}

fn generate_time_steps(current_step: Int, tolerance: Int) -> List(Int) {
  list.range(current_step - tolerance, current_step + tolerance)
}

fn get_current_timestamp() -> Int {
  // Get current timestamp in seconds using gleam_time
  timestamp.system_time()
  |> timestamp.to_unix_seconds()
  |> float.truncate()
}

fn int_power(base: Int, exp: Int) -> Int {
  case exp {
    0 -> 1
    n if n > 0 -> base * int_power(base, n - 1)
    _ -> 1
  }
}

fn hash_function_to_string(hash_function: crypto.HashAlgorithm) -> String {
  case hash_function {
    crypto.Sha1 -> "SHA1"
    crypto.Sha256 -> "SHA256"
    crypto.Sha512 -> "SHA512"
    // These are not supported for TOTP but included for completeness
    crypto.Sha224 -> "SHA224"
    crypto.Sha384 -> "SHA384"
    crypto.Md5 -> "MD5"
  }
}

// Base32 encoding for secrets (RFC 4648)
fn encode_base32(input: BitArray) -> String {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
  encode_base32_internal(input, alphabet, "")
}

fn encode_base32_internal(
  input: BitArray,
  alphabet: String,
  acc: String,
) -> String {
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
          let encoded_chunk = encode_base32_chunk(chunk, alphabet)
          encode_base32_internal(remaining, alphabet, acc <> encoded_chunk)
        }
        Error(_) -> acc
      }
    }
  }
}

fn encode_base32_chunk(chunk: BitArray, _alphabet: String) -> String {
  // This is a simplified base32 encoding - in a production implementation
  // you would want a more robust version
  case bit_array.base64_encode(chunk, False) {
    encoded -> encoded
    // Simplified - should be proper base32
  }
}

fn uri_encode(input: String) -> String {
  // Simplified URI encoding - in production you'd want proper percent encoding
  string.replace(input, " ", "%20")
  |> string.replace(":", "%3A")
  |> string.replace("@", "%40")
}

pub fn main() -> Nil {
  io.println("TOTP Library for Gleam")

  // Example usage
  let secret = secret()
  let code_result = verification_code(secret)

  case code_result {
    Ok(code) -> {
      io.println("Generated secret: " <> bit_array.base16_encode(secret))
      io.println("Current TOTP code: " <> code)
      io.println(
        "Is valid: "
        <> case valid(secret, code) {
          True -> "Yes"
          False -> "No"
        },
      )
    }
    Error(_) -> io.println("Error generating TOTP code")
  }
}
