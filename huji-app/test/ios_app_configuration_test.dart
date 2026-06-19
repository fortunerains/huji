import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:huji_app/constants/autoclip_constants.dart';

void main() {
  group('iOS app configuration', () {
    test('uses iOS 18 deployment target for Runner and pods', () {
      final podfile = File('ios/Podfile').readAsStringSync();
      expect(podfile, contains("platform :ios, '18.0'"));
      expect(
        podfile,
        contains(
          "config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '18.0'",
        ),
      );

      final projectFile = File(
        'ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      expect(
        RegExp(
          r'IPHONEOS_DEPLOYMENT_TARGET = 18\.0;',
        ).allMatches(projectFile).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        projectFile,
        isNot(contains('IPHONEOS_DEPLOYMENT_TARGET = 14.0;')),
      );
    });

    test('bundles classifier models as Flutter assets', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/models/'));

      const expectedModels = {
        AutoclipConstants.pingPongModelName:
            'assets/models/ping_pong_singles.tflite',
        AutoclipConstants.badmintonModelName:
            'assets/models/badminton_singles.tflite',
      };

      expect(AutoclipConstants.modelNamePathMapping, expectedModels);

      for (final modelPath in expectedModels.values) {
        final model = File(modelPath);
        expect(model.existsSync(), isTrue, reason: '$modelPath should exist');
        expect(model.lengthSync(), greaterThan(1024 * 1024));
      }
    });
  });
}
