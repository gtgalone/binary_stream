## Unreleased

- Fix reading negative values with `readInt24`, `readInt24LE` and `readVarInt64ZE`.
- Fix `writeUint24` and `writeUint24LE` for values above 8388607 when assertions are enabled.
- Fix `readVarInt32` and `writeVarInt32` on the web.
- Reading past the end now always throws a `FormatException`, also in release builds.
- Writing an integer that does not fit now throws a `RangeError` instead of truncating it (8 to 32 bit methods, including `VarInt32` and `VarUint32`).
- `skip` now throws a `FormatException` for a negative length or when skipping past the end. Use `addOffsetRead` to move back.
- `addOffsetWrite` grows the buffer when needed and fills skipped bytes with zeros.
- Reusing a stream no longer changes bytes returned by `binary` and `byteData`, or bytes passed to the stream.
- `clone` returns an independent copy.

## 1.0.17

- Improve performance.

## 1.0.16

- Add more options.

## 1.0.15

- Improve performance.

## 1.0.9

- Change vector_math_64 to vector_math.

## 1.0.8

- Add clear binary to clear.

## 1.0.7

- Add set buffer and clear.

## 1.0.6

- Add uuid.

## 1.0.5

- Add vector2.

## 1.0.4

- Add vector3 for var int.

## 1.0.3

- Change name of functions.

## 1.0.2

- Change to vector64.

## 1.0.1

- Compact methods.

## 1.0.0

- Initial version.
