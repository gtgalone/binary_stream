import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:uuid/uuid.dart';
import 'package:vector_math/vector_math.dart';

class BinaryStream {
  static const int _initialCapacity = 1024;
  late Uint8List _buffer;
  late ByteData _byteData;
  int _readIndex = 0;
  int _writeIndex = 0;

  /// End of the bytes written before the write index was moved back.
  int _rewoundEnd = 0;

  /// Whether [_buffer] is also visible outside of this stream, because it was
  /// passed in by the caller or handed out as a view. Such a buffer is replaced
  /// instead of being overwritten.
  bool _shared = false;

  /// Creates a new BinaryStream instance.
  ///
  /// A [Uint8List] is used without copying, and is never modified.
  BinaryStream({List<int>? bytes, int capacity = _initialCapacity}) {
    if (bytes != null) {
      _buffer = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      _writeIndex = bytes.length;
      _shared = bytes is Uint8List;
    } else {
      _buffer = Uint8List(capacity);
    }
    _byteData = ByteData.sublistView(_buffer);
  }

  /// Returns the encoded bytes without copying them.
  ///
  /// The returned bytes stay valid after the stream is cleared and reused.
  List<int> get binary {
    _shared = true;
    return Uint8List.sublistView(_buffer, 0, _writeIndex);
  }

  int get readIndex => _readIndex;
  int get writeIndex => _writeIndex;

  /// Returns the encoded bytes as [ByteData] without copying them.
  ByteData get byteData {
    _shared = true;
    return ByteData.sublistView(_buffer, 0, _writeIndex);
  }

  /// Returns a copy of the encoded bytes as a [ByteBuffer].
  ByteBuffer get buffer => _buffer.sublist(0, _writeIndex).buffer;

  int get _writtenEnd => max(_writeIndex, _rewoundEnd);

  /// Moves to a new, unshared buffer, keeping the first [keep] bytes.
  void _replaceBuffer(int capacity, int keep) {
    final newBuffer = Uint8List(capacity);
    newBuffer.setRange(0, keep, _buffer);
    _buffer = newBuffer;
    _byteData = ByteData.sublistView(newBuffer);
    _shared = false;
  }

  void _ensureCapacity(int length) {
    final requiredCapacity = _writeIndex + length;
    if (requiredCapacity <= _buffer.length) {
      return;
    }

    var newCapacity = _buffer.isEmpty ? _initialCapacity : _buffer.length * 2;
    while (newCapacity < requiredCapacity) {
      newCapacity *= 2;
    }

    _replaceBuffer(newCapacity, _writtenEnd);
  }

  /// Reads a slice of bytes by the given length.
  List<int> read(int len) {
    doReadAssertions(len);
    final res = Uint8List(len);
    res.setRange(0, len, _buffer, _readIndex);
    _readIndex += len;
    return res;
  }

  /// Appends bytes to the main bytes.
  void write(List<int> bytes) {
    _ensureCapacity(bytes.length);
    if (bytes is Uint8List) {
      _buffer.setAll(_writeIndex, bytes);
    } else {
      for (int i = 0; i < bytes.length; i++) {
        _buffer[_writeIndex + i] = bytes[i];
      }
    }
    _writeIndex += bytes.length;
  }

  int readInt8() {
    doReadAssertions(1);
    return _byteData.getInt8(_readIndex++);
  }

  /// Writes the low 8 bits of [v], which must be in the range -128..255.
  void writeInt8(int v) {
    _checkWriteRange(v, -128, 255);
    _ensureCapacity(1);
    _byteData.setInt8(_writeIndex++, v);
  }

  int readUint8() {
    doReadAssertions(1);
    return _buffer[_readIndex++];
  }

  /// Writes the low 8 bits of [v], which must be in the range -128..255.
  void writeUint8(int v) {
    _checkWriteRange(v, -128, 255);
    _ensureCapacity(1);
    _buffer[_writeIndex++] = v & 0xff;
  }

  bool readBoolean() {
    return readUint8() == 1;
  }

  void writeBoolean(bool v) {
    writeUint8(v ? 1 : 0);
  }

  int readInt16() {
    doReadAssertions(2);
    final val = _byteData.getInt16(_readIndex);
    _readIndex += 2;
    return val;
  }

  void writeInt16(int v) {
    _checkWriteRange(v, -32768, 32767);
    _ensureCapacity(2);
    _byteData.setInt16(_writeIndex, v);
    _writeIndex += 2;
  }

  int readInt16LE() {
    doReadAssertions(2);
    final val = _byteData.getInt16(_readIndex, Endian.little);
    _readIndex += 2;
    return val;
  }

  void writeInt16LE(int v) {
    _checkWriteRange(v, -32768, 32767);
    _ensureCapacity(2);
    _byteData.setInt16(_writeIndex, v, Endian.little);
    _writeIndex += 2;
  }

  int readUint16() {
    doReadAssertions(2);
    final val = _byteData.getUint16(_readIndex);
    _readIndex += 2;
    return val;
  }

  void writeUint16(int v) {
    _checkWriteRange(v, 0, 65535);
    _ensureCapacity(2);
    _byteData.setUint16(_writeIndex, v);
    _writeIndex += 2;
  }

  int readUint16LE() {
    doReadAssertions(2);
    final val = _byteData.getUint16(_readIndex, Endian.little);
    _readIndex += 2;
    return val;
  }

  void writeUint16LE(int v) {
    _checkWriteRange(v, 0, 65535);
    _ensureCapacity(2);
    _byteData.setUint16(_writeIndex, v, Endian.little);
    _writeIndex += 2;
  }

  int readInt24() => readUint24().toSigned(24);

  void writeInt24(int v) {
    _checkWriteRange(v, -8388608, 8388607);
    _putInt24(v);
  }

  int readInt24LE() => readUint24LE().toSigned(24);

  void writeInt24LE(int v) {
    _checkWriteRange(v, -8388608, 8388607);
    _putInt24LE(v);
  }

  int readUint24() {
    doReadAssertions(3);
    final b1 = _buffer[_readIndex++];
    final b2 = _buffer[_readIndex++];
    final b3 = _buffer[_readIndex++];
    return (b1 << 16) | (b2 << 8) | b3;
  }

  void writeUint24(int v) {
    _checkWriteRange(v, 0, 16777215);
    _putInt24(v);
  }

  int readUint24LE() {
    doReadAssertions(3);
    final b1 = _buffer[_readIndex++];
    final b2 = _buffer[_readIndex++];
    final b3 = _buffer[_readIndex++];
    return (b3 << 16) | (b2 << 8) | b1;
  }

  void writeUint24LE(int v) {
    _checkWriteRange(v, 0, 16777215);
    _putInt24LE(v);
  }

  void _putInt24(int v) {
    _ensureCapacity(3);
    _buffer[_writeIndex++] = (v >> 16) & 0xff;
    _buffer[_writeIndex++] = (v >> 8) & 0xff;
    _buffer[_writeIndex++] = v & 0xff;
  }

  void _putInt24LE(int v) {
    _ensureCapacity(3);
    _buffer[_writeIndex++] = v & 0xff;
    _buffer[_writeIndex++] = (v >> 8) & 0xff;
    _buffer[_writeIndex++] = (v >> 16) & 0xff;
  }

  int readInt32() {
    doReadAssertions(4);
    final val = _byteData.getInt32(_readIndex);
    _readIndex += 4;
    return val;
  }

  /// Writes the low 32 bits of [v], which must be in the range
  /// -2147483648..4294967295.
  void writeInt32(int v) {
    _checkWriteRange(v, -2147483648, 4294967295);
    _ensureCapacity(4);
    _byteData.setInt32(_writeIndex, v);
    _writeIndex += 4;
  }

  int readInt32LE() {
    doReadAssertions(4);
    final val = _byteData.getInt32(_readIndex, Endian.little);
    _readIndex += 4;
    return val;
  }

  /// Writes the low 32 bits of [v], which must be in the range
  /// -2147483648..4294967295.
  void writeInt32LE(int v) {
    _checkWriteRange(v, -2147483648, 4294967295);
    _ensureCapacity(4);
    _byteData.setInt32(_writeIndex, v, Endian.little);
    _writeIndex += 4;
  }

  int readUint32() {
    doReadAssertions(4);
    final val = _byteData.getUint32(_readIndex);
    _readIndex += 4;
    return val;
  }

  void writeUint32(int v) {
    _checkWriteRange(v, 0, 4294967295);
    _ensureCapacity(4);
    _byteData.setUint32(_writeIndex, v);
    _writeIndex += 4;
  }

  int readUint32LE() {
    doReadAssertions(4);
    final val = _byteData.getUint32(_readIndex, Endian.little);
    _readIndex += 4;
    return val;
  }

  void writeUint32LE(int v) {
    _checkWriteRange(v, 0, 4294967295);
    _ensureCapacity(4);
    _byteData.setUint32(_writeIndex, v, Endian.little);
    _writeIndex += 4;
  }

  double readFloat32() {
    doReadAssertions(4);
    final val = _byteData.getFloat32(_readIndex);
    _readIndex += 4;
    return val;
  }

  void writeFloat32(double v) {
    doWriteAssertions(v, -3.4028234663852886e38, 3.4028234663852886e38);
    _ensureCapacity(4);
    _byteData.setFloat32(_writeIndex, v);
    _writeIndex += 4;
  }

  double readFloat32LE() {
    doReadAssertions(4);
    final val = _byteData.getFloat32(_readIndex, Endian.little);
    _readIndex += 4;
    return val;
  }

  void writeFloat32LE(double v) {
    doWriteAssertions(v, -3.4028234663852886e38, 3.4028234663852886e38);
    _ensureCapacity(4);
    _byteData.setFloat32(_writeIndex, v, Endian.little);
    _writeIndex += 4;
  }

  double readFloat64() {
    doReadAssertions(8);
    final val = _byteData.getFloat64(_readIndex);
    _readIndex += 8;
    return val;
  }

  void writeFloat64(double v) {
    doWriteAssertions(v, -1.7976931348623157e308, 1.7976931348623157e308);
    _ensureCapacity(8);
    _byteData.setFloat64(_writeIndex, v);
    _writeIndex += 8;
  }

  double readFloat64LE() {
    doReadAssertions(8);
    final val = _byteData.getFloat64(_readIndex, Endian.little);
    _readIndex += 8;
    return val;
  }

  void writeFloat64LE(double v) {
    doWriteAssertions(v, -1.7976931348623157e308, 1.7976931348623157e308);
    _ensureCapacity(8);
    _byteData.setFloat64(_writeIndex, v, Endian.little);
    _writeIndex += 8;
  }

  int readInt64() {
    doReadAssertions(8);
    final val = _byteData.getInt64(_readIndex);
    _readIndex += 8;
    return val;
  }

  void writeInt64(int v) {
    _ensureCapacity(8);
    _byteData.setInt64(_writeIndex, v);
    _writeIndex += 8;
  }

  int readInt64LE() {
    doReadAssertions(8);
    final val = _byteData.getInt64(_readIndex, Endian.little);
    _readIndex += 8;
    return val;
  }

  void writeInt64LE(int v) {
    _ensureCapacity(8);
    _byteData.setInt64(_writeIndex, v, Endian.little);
    _writeIndex += 8;
  }

  int readUint64() {
    doReadAssertions(8);
    final val = _byteData.getUint64(_readIndex);
    _readIndex += 8;
    return val;
  }

  void writeUint64(int v) {
    _ensureCapacity(8);
    _byteData.setUint64(_writeIndex, v);
    _writeIndex += 8;
  }

  int readUint64LE() {
    doReadAssertions(8);
    final val = _byteData.getUint64(_readIndex, Endian.little);
    _readIndex += 8;
    return val;
  }

  void writeUint64LE(int v) {
    _ensureCapacity(8);
    _byteData.setUint64(_writeIndex, v, Endian.little);
    _writeIndex += 8;
  }

  int readVarInt32() {
    final raw = readVarUint32();
    return ((raw >>> 1) ^ -(raw & 1)).toSigned(32);
  }

  /// Writes the low 32 bits of [v], which must be in the range
  /// -2147483648..4294967295.
  void writeVarInt32(int v) {
    _checkWriteRange(v, -2147483648, 4294967295);
    final v2 = v.toSigned(32);
    writeVarUint32(((v2 << 1) ^ (v2 >> 31)).toUnsigned(32));
  }

  int readVarUint32() {
    int value = 0;
    for (int i = 0; i <= 28; i += 7) {
      int b = readUint8();
      value |= (b & 0x7f) << i;
      if ((b & 0x80) == 0) return value;
    }
    throw FormatException('VarInt did not terminate after 5 bytes!');
  }

  void writeVarUint32(int v) {
    _checkWriteRange(v, 0, 4294967295);
    int v2 = v;
    while ((v2 >>> 7) != 0) {
      writeUint8((v2 & 0x7f) | 0x80);
      v2 >>>= 7;
    }
    writeUint8(v2 & 0x7f);
  }

  int readVarInt64ZE() {
    final raw = readVarUint64();
    return (raw >>> 1) ^ -(raw & 1);
  }

  void writeVarInt64ZE(int v) {
    writeVarUint64((v << 1) ^ (v >> 63));
  }

  int readVarUint64() {
    int value = 0;
    for (int i = 0; i <= 63; i += 7) {
      int b = readUint8();
      value |= (b & 0x7f) << i;
      if ((b & 0x80) == 0) return value;
    }
    throw FormatException('VarLong did not terminate after 10 bytes!');
  }

  void writeVarUint64(int v) {
    int v2 = v;
    for (int i = 0; i < 10; ++i) {
      if ((v2 >>> 7) != 0) {
        writeUint8((v2 & 0x7f) | 0x80);
      } else {
        writeUint8(v2 & 0x7f);
        break;
      }
      v2 >>>= 7;
    }
  }

  String readString({int Function()? funcLength}) {
    final length = (funcLength != null) ? funcLength() : readVarUint32();
    doReadAssertions(length);
    final view = Uint8List.sublistView(
      _buffer,
      _readIndex,
      _readIndex + length,
    );
    _readIndex += length;
    return _utf8Codec.decode(view);
  }

  void writeString(String v, {void Function(int)? funcLength}) {
    final bytes = _utf8Codec.encode(v);
    if (funcLength != null) {
      funcLength(bytes.length);
    } else {
      writeVarUint32(bytes.length);
    }
    _ensureCapacity(bytes.length);
    _buffer.setAll(_writeIndex, bytes);
    _writeIndex += bytes.length;
  }

  String readLELengthASCIIString({int Function()? funcLength}) {
    final length = (funcLength != null) ? funcLength() : readUint32LE();
    doReadAssertions(length);
    final view = Uint8List.sublistView(
      _buffer,
      _readIndex,
      _readIndex + length,
    );
    _readIndex += length;
    return _ascii8Codec.decode(view);
  }

  void writeLELengthASCIIString(String v, {void Function(int)? funcLength}) {
    final bytes = _ascii8Codec.encode(v);
    if (funcLength != null) {
      funcLength(bytes.length);
    } else {
      writeUint32LE(bytes.length);
    }
    _ensureCapacity(bytes.length);
    _buffer.setAll(_writeIndex, bytes);
    _writeIndex += bytes.length;
  }

  Vector3 readVector3() => Vector3(readFloat32(), readFloat32(), readFloat32());

  void writeVector3(Vector3 v) {
    writeFloat32(v.x);
    writeFloat32(v.y);
    writeFloat32(v.z);
  }

  (int, int, int) readVector3Int() => (readInt32(), readInt32(), readInt32());

  void writeVector3Int(int x, int y, int z) {
    writeInt32(x);
    writeInt32(y);
    writeInt32(z);
  }

  Vector3 readVector3LE() =>
      Vector3(readFloat32LE(), readFloat32LE(), readFloat32LE());

  void writeVector3LE(Vector3 v) {
    writeFloat32LE(v.x);
    writeFloat32LE(v.y);
    writeFloat32LE(v.z);
  }

  (int, int, int) readVector3IntLE() =>
      (readInt32LE(), readInt32LE(), readInt32LE());

  void writeVector3IntLE(int x, int y, int z) {
    writeInt32LE(x);
    writeInt32LE(y);
    writeInt32LE(z);
  }

  (int, int, int) readVector3VarInt32() =>
      (readVarInt32(), readVarInt32(), readVarInt32());

  void writeVector3VarInt32(int x, int y, int z) {
    writeVarInt32(x);
    writeVarInt32(y);
    writeVarInt32(z);
  }

  Vector2 readVector2() => Vector2(readFloat32(), readFloat32());

  void writeVector2(Vector2 v) {
    writeFloat32(v.x);
    writeFloat32(v.y);
  }

  (int, int) readVector2Int() => (readInt32(), readInt32());

  void writeVector2Int(int x, int y) {
    writeInt32(x);
    writeInt32(y);
  }

  Vector2 readVector2LE() => Vector2(readFloat32LE(), readFloat32LE());

  void writeVector2LE(Vector2 v) {
    writeFloat32LE(v.x);
    writeFloat32LE(v.y);
  }

  (int, int) readVector2IntLE() => (readInt32LE(), readInt32LE());

  void writeVector2IntLE(int x, int y) {
    writeInt32LE(x);
    writeInt32LE(y);
  }

  (int, int) readVector2VarInt32() => (readVarInt32(), readVarInt32());

  void writeVector2VarInt32(int x, int y) {
    writeVarInt32(x);
    writeVarInt32(y);
  }

  String readUuid() {
    doReadAssertions(16);
    final buf = Uint8List.sublistView(_buffer, _readIndex, _readIndex + 16);
    _readIndex += 16;
    return Uuid.unparse(buf);
  }

  void writeUuid(String v) {
    final b = Uuid.parseAsByteList(v);
    _ensureCapacity(16);
    _buffer.setAll(_writeIndex, b);
    _writeIndex += 16;
  }

  int addOffsetRead(int len) => (_readIndex += len) - len;

  /// Moves the write index by [len] and returns the previous one.
  ///
  /// Moving forward fills bytes that were not written yet with zeros. Moving
  /// back keeps the bytes after the new index, so that a reserved field can be
  /// filled in later.
  int addOffsetWrite(int len) {
    final start = _writeIndex;
    final end = start + len;
    if (end < 0) {
      throw RangeError.value(
        len,
        'len',
        'Moves before the start of the buffer',
      );
    }
    if (len < 0) {
      _rewoundEnd = _writtenEnd;
      if (_shared) _replaceBuffer(_buffer.length, _rewoundEnd);
    } else {
      _ensureCapacity(len);
      final writtenEnd = _writtenEnd;
      if (end > writtenEnd) _buffer.fillRange(writtenEnd, end, 0);
    }
    _writeIndex = end;
    return start;
  }

  bool feof() {
    return _writeIndex <= _readIndex;
  }

  List<int> readRemaining() {
    final list = read(_writeIndex - _readIndex);
    return list;
  }

  /// Skips [len] bytes, which must be available to read.
  ///
  /// Use [addOffsetRead] to move back.
  void skip(int len) {
    doReadAssertions(len);
    _readIndex += len;
  }

  /// Throws a [FormatException] unless [v] more bytes can be read.
  void doReadAssertions(int v) {
    if (v < 0 || _writeIndex - _readIndex < v) _throwCannotRead(v);
  }

  Never _throwCannotRead(int v) => throw FormatException(
    'Cannot read without buffer data! Need $v but have ${_writeIndex - _readIndex}',
  );

  /// Throws a [RangeError] if [v] would be truncated when written.
  void _checkWriteRange(int v, int min, int max) {
    if (v < min || v > max) throw RangeError.range(v, min, max);
  }

  void doWriteAssertions(num v, num min, num max) {
    assert(
      (v >= min) && (v <= max),
      'Value out of bounds: value=$v, min=$min, max=$max',
    );
  }

  void resetOffset() {
    if (_shared) {
      final capacity = max(_initialCapacity, _writtenEnd);
      _replaceBuffer(min(_buffer.length, capacity), 0);
    }
    _readIndex = 0;
    _writeIndex = 0;
    _rewoundEnd = 0;
  }

  void clear() {
    resetOffset();
  }

  void reset([List<int>? bytes]) {
    if (bytes != null) {
      _buffer = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      _writeIndex = bytes.length;
      _byteData = ByteData.sublistView(_buffer);
      _readIndex = 0;
      _rewoundEnd = 0;
      _shared = bytes is Uint8List;
    } else {
      clear();
    }
  }

  /// Returns an independent copy, positioned at the start.
  BinaryStream clone() {
    return BinaryStream(bytes: _buffer.sublist(0, _writeIndex));
  }
}

const _utf8Codec = Utf8Codec();
const _ascii8Codec = AsciiCodec();
