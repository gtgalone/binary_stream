import 'dart:typed_data';

import 'package:binary_stream/binary_stream.dart';
import 'package:test/test.dart';

void main() {
  group('A group of tests', () {
    final binaryStream = BinaryStream();

    setUp(() {
      binaryStream.writeInt32(1);
    });

    test('First Test', () {
      expect(binaryStream.readInt32(), 1);
    });
  });

  group('integer round trips', () {
    void roundTrip(
      String name,
      List<int> values,
      void Function(BinaryStream, int) write,
      int Function(BinaryStream) read, {
      String? testOn,
    }) {
      test(name, () {
        for (final value in values) {
          final stream = BinaryStream();
          write(stream, value);
          expect(read(stream), value);
          expect(stream.feof(), isTrue, reason: 'left over after $value');
        }
      }, testOn: testOn);
    }

    const int8 = [0, 1, -1, 127, -128];
    const uint8 = [0, 1, 128, 255];
    const int16 = [0, 1, -1, 32767, -32768];
    const uint16 = [0, 1, 32768, 65535];
    const int24 = [0, 1, -1, 8388607, -8388608];
    const uint24 = [0, 1, 8388607, 8388608, 16777215];
    const int32 = [0, 1, -1, 300, -300, 2147483647, -2147483648];
    const uint32 = [0, 1, 127, 128, 2147483648, 4294967295];
    final int64 = [...int32, 1 << 62, -1 << 62, ~(-1 << 63), -1 << 63];

    roundTrip('Int8', int8, (s, v) => s.writeInt8(v), (s) => s.readInt8());
    roundTrip('Uint8', uint8, (s, v) => s.writeUint8(v), (s) => s.readUint8());
    roundTrip('Int16', int16, (s, v) => s.writeInt16(v), (s) => s.readInt16());
    roundTrip(
      'Int16LE',
      int16,
      (s, v) => s.writeInt16LE(v),
      (s) => s.readInt16LE(),
    );
    roundTrip(
      'Uint16',
      uint16,
      (s, v) => s.writeUint16(v),
      (s) => s.readUint16(),
    );
    roundTrip(
      'Uint16LE',
      uint16,
      (s, v) => s.writeUint16LE(v),
      (s) => s.readUint16LE(),
    );
    roundTrip('Int24', int24, (s, v) => s.writeInt24(v), (s) => s.readInt24());
    roundTrip(
      'Int24LE',
      int24,
      (s, v) => s.writeInt24LE(v),
      (s) => s.readInt24LE(),
    );
    roundTrip(
      'Uint24',
      uint24,
      (s, v) => s.writeUint24(v),
      (s) => s.readUint24(),
    );
    roundTrip(
      'Uint24LE',
      uint24,
      (s, v) => s.writeUint24LE(v),
      (s) => s.readUint24LE(),
    );
    roundTrip('Int32', int32, (s, v) => s.writeInt32(v), (s) => s.readInt32());
    roundTrip(
      'Int32LE',
      int32,
      (s, v) => s.writeInt32LE(v),
      (s) => s.readInt32LE(),
    );
    roundTrip(
      'Uint32',
      uint32,
      (s, v) => s.writeUint32(v),
      (s) => s.readUint32(),
    );
    roundTrip(
      'Uint32LE',
      uint32,
      (s, v) => s.writeUint32LE(v),
      (s) => s.readUint32LE(),
    );
    roundTrip(
      'VarInt32',
      int32,
      (s, v) => s.writeVarInt32(v),
      (s) => s.readVarInt32(),
    );
    roundTrip(
      'VarUint32',
      uint32,
      (s, v) => s.writeVarUint32(v),
      (s) => s.readVarUint32(),
    );

    // 64 bit integers are not supported when compiled to JavaScript.
    roundTrip(
      'Int64',
      int64,
      (s, v) => s.writeInt64(v),
      (s) => s.readInt64(),
      testOn: 'vm',
    );
    roundTrip(
      'Int64LE',
      int64,
      (s, v) => s.writeInt64LE(v),
      (s) => s.readInt64LE(),
      testOn: 'vm',
    );
    roundTrip(
      'VarInt64ZE',
      int64,
      (s, v) => s.writeVarInt64ZE(v),
      (s) => s.readVarInt64ZE(),
      testOn: 'vm',
    );
    roundTrip(
      'VarUint64',
      int64,
      (s, v) => s.writeVarUint64(v),
      (s) => s.readVarUint64(),
      testOn: 'vm',
    );

    test('VarInt32 uses the zigzag encoding', () {
      final stream = BinaryStream();
      for (final value in [0, -1, 1, -2]) {
        stream.writeVarInt32(value);
      }
      expect(stream.binary, [0, 1, 2, 3]);
    });
  });

  test('other types round trip', () {
    const uuid = '550e8400-e29b-41d4-a716-446655440000';
    final stream = BinaryStream()
      ..writeBoolean(true)
      ..writeFloat32(1.5)
      ..writeFloat64LE(-2.25)
      ..writeString('hello 안녕')
      ..writeLELengthASCIIString('ascii')
      ..writeUuid(uuid)
      ..writeVector3VarInt32(1, -2, 3);

    expect(stream.readBoolean(), isTrue);
    expect(stream.readFloat32(), 1.5);
    expect(stream.readFloat64LE(), -2.25);
    expect(stream.readString(), 'hello 안녕');
    expect(stream.readLELengthASCIIString(), 'ascii');
    expect(stream.readUuid(), uuid);
    expect(stream.readVector3VarInt32(), (1, -2, 3));
    expect(stream.feof(), isTrue);
  });

  group('truncated input', () {
    final reads = <String, void Function(BinaryStream)>{
      'Int8': (s) => s.readInt8(),
      'Uint8': (s) => s.readUint8(),
      'Int16': (s) => s.readInt16(),
      'Uint24': (s) => s.readUint24(),
      'Int32LE': (s) => s.readInt32LE(),
      'Float64': (s) => s.readFloat64(),
      'VarUint32': (s) => s.readVarUint32(),
      'VarUint64': (s) => s.readVarUint64(),
      'Uuid': (s) => s.readUuid(),
      'bytes': (s) => s.read(1),
      'skip': (s) => s.skip(1),
    };
    for (final MapEntry(key: name, value: read) in reads.entries) {
      test('$name throws a FormatException', () {
        final stream = BinaryStream();
        expect(() => read(stream), throwsFormatException);
        expect(stream.readIndex, 0);
      });
    }

    test('does not expose bytes of a previous packet', () {
      final stream = BinaryStream()..writeString('SECRET-TOKEN');
      stream.clear();
      stream.writeVarUint32(12);
      expect(stream.readString, throwsFormatException);
    });

    test('negative length throws a FormatException', () {
      final stream = BinaryStream()..writeInt32(-1);
      expect(
        () => stream.readString(funcLength: stream.readInt32),
        throwsFormatException,
      );
      expect(() => stream.read(-1), throwsFormatException);
    });

    test('skip stays inside the written bytes', () {
      final stream = BinaryStream()..write([1, 2, 3]);
      stream.skip(2);
      expect(stream.readUint8(), 3);
      stream.skip(0);
      expect(() => stream.skip(1), throwsFormatException);
      expect(() => stream.skip(-1), throwsFormatException);
      expect(stream.readIndex, 3);

      stream.addOffsetRead(-3);
      expect(stream.readUint8(), 1);
    });

    test('unterminated varint throws a FormatException', () {
      final bytes = List.filled(11, 0x80);
      expect(BinaryStream(bytes: bytes).readVarUint32, throwsFormatException);
      expect(BinaryStream(bytes: bytes).readVarUint64, throwsFormatException);
    });
  });

  group('out of range writes', () {
    final writes = <String, void Function(BinaryStream)>{
      'Int8': (s) => s.writeInt8(256),
      'Uint8': (s) => s.writeUint8(256),
      'Int16': (s) => s.writeInt16(32768),
      'Uint16': (s) => s.writeUint16(65536),
      'Uint16LE': (s) => s.writeUint16LE(-1),
      'Int24': (s) => s.writeInt24(8388608),
      'Uint24LE': (s) => s.writeUint24LE(16777216),
      'Uint32': (s) => s.writeUint32(4294967296),
      'Int32': (s) => s.writeInt32(4294967296),
      'Int32LE': (s) => s.writeInt32LE(-2147483649),
      'VarInt32': (s) => s.writeVarInt32(4294967296),
      'negative VarUint32': (s) => s.writeVarUint32(-1),
      'VarUint32': (s) => s.writeVarUint32(4294967296),
    };
    for (final MapEntry(key: name, value: write) in writes.entries) {
      test('$name throws a RangeError', () {
        final stream = BinaryStream();
        expect(() => write(stream), throwsRangeError);
        expect(stream.writeIndex, 0);
      });
    }

    test('8 bit writes accept signed and unsigned bytes', () {
      final stream = BinaryStream()
        ..writeUint8(-1)
        ..writeInt8(200);
      expect(stream.binary, [255, 200]);
    });

    test('32 bit writes accept signed and unsigned values', () {
      final stream = BinaryStream()
        ..writeInt32(0xffffffff)
        ..writeInt32LE(0x80000000)
        ..writeVarInt32(0xffffffff);
      expect(stream.readUint32(), 0xffffffff);
      expect(stream.readUint32LE(), 0x80000000);
      expect(stream.readVarInt32(), -1);
    });

    test('string length that does not fit its prefix throws', () {
      final stream = BinaryStream();
      expect(
        () => stream.writeString('A' * 256, funcLength: stream.writeUint8),
        throwsRangeError,
      );
      expect(
        () => stream.writeString('A' * 65536, funcLength: stream.writeUint16),
        throwsRangeError,
      );
      expect(stream.writeIndex, 0);
    });
  });

  group('addOffsetWrite', () {
    test('fills reserved bytes with zeros', () {
      final stream = BinaryStream()..writeString('SECRET-TOKEN');
      stream.clear();
      expect(stream.addOffsetWrite(13), 0);
      expect(stream.binary, List.filled(13, 0));
    });

    test('does not expose rewound bytes after clear', () {
      final stream = BinaryStream()..writeString('SECRET-TOKEN');
      stream.addOffsetWrite(-13);
      stream.clear();
      stream.addOffsetWrite(13);
      expect(stream.binary, List.filled(13, 0));
    });

    test('grows past the capacity', () {
      final stream = BinaryStream(capacity: 8)..writeUint8(1);
      stream.addOffsetWrite(16);
      stream.writeUint8(2);
      expect(stream.binary, [1, ...List.filled(16, 0), 2]);
    });

    test('keeps the body when a reserved field is filled in later', () {
      final stream = BinaryStream(capacity: 8);
      final start = stream.addOffsetWrite(2);
      stream.write([7, 8, 9]);
      final end = stream.writeIndex;
      stream.addOffsetWrite(start - end);
      stream.writeUint16(3);
      stream.addOffsetWrite(end - stream.writeIndex);
      expect(stream.binary, [0, 3, 7, 8, 9]);
    });

    test('keeps rewound bytes when growing', () {
      final stream = BinaryStream(capacity: 4)..write([1, 2, 3, 4]);
      stream.addOffsetWrite(-4);
      stream.addOffsetWrite(6);
      expect(stream.binary, [1, 2, 3, 4, 0, 0]);
    });

    test('cannot move before the start', () {
      final stream = BinaryStream()..writeUint8(1);
      expect(() => stream.addOffsetWrite(-2), throwsRangeError);
      expect(stream.writeIndex, 1);
    });
  });

  group('shared buffers are not overwritten', () {
    test('binary and byteData after clear', () {
      final stream = BinaryStream()..write([1, 2, 3]);
      final binary = stream.binary;
      stream.clear();
      stream.write([4, 5, 6]);
      final byteData = stream.byteData;
      stream.reset();
      stream.write([7, 8, 9]);

      expect(binary, [1, 2, 3]);
      expect(Uint8List.sublistView(byteData), [4, 5, 6]);
      expect(stream.binary, [7, 8, 9]);
    });

    test('binary after moving the write index back', () {
      final stream = BinaryStream()..write([1, 2, 3]);
      final binary = stream.binary;
      stream.addOffsetWrite(-3);
      stream.writeUint8(9);
      stream.addOffsetWrite(2);

      expect(binary, [1, 2, 3]);
      expect(stream.binary, [9, 2, 3]);
    });

    test('bytes passed to the constructor and reset', () {
      final first = Uint8List.fromList([1, 2, 3]);
      final second = Uint8List.fromList([4, 5, 6]);
      final stream = BinaryStream(bytes: first)..clear();
      stream.write([9, 9, 9]);
      stream.reset(second);
      stream.clear();
      stream.write([9, 9, 9]);

      expect(first, [1, 2, 3]);
      expect(second, [4, 5, 6]);
    });

    test('clone is independent', () {
      final stream = BinaryStream()..write([1, 2, 3]);
      stream.readUint8();
      final clone = stream.clone();
      expect(clone.readIndex, 0);

      clone.clear();
      clone.write([9, 9, 9]);
      expect(stream.binary, [1, 2, 3]);

      stream.clear();
      stream.write([5, 5, 5]);
      expect(clone.binary, [9, 9, 9]);
    });
  });
}
