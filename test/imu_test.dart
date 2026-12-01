import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/clip_review.dart';

void main() {
  test(
    'Validasi IMU memakai urutan timestamp per sensor dan data CSV',
    () async {
      final dir = await Directory.systemTemp.createTemp('imu-check-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/imu.csv');
      const header = 'timestamp,sensor,x,y,z\n';
      await file.writeAsString('${header}5,ACCEL,0,0,9.8\n4,GYRO,0,0,0\n');
      expect(await inspectImu(file), {'ACCEL': 1, 'GYRO': 1});
      await file.writeAsString(header);
      expect(await inspectImu(file), {'ACCEL': 0, 'GYRO': 0});
      await file.writeAsString('${header}5,ACCEL,0,0,1\n4,ACCEL,0,0,1\n');
      expect(await inspectImu(file), isEmpty);
    },
  );
}
