import 'dart:io';
import 'dart:ui' as ui;

import 'package:aquaverse_farmer_app/core/assistant/on_device_model.dart';
import 'package:aquaverse_farmer_app/core/data/sent_photos.dart';
import 'package:aquaverse_farmer_app/core/database/database.dart';
import 'package:aquaverse_farmer_app/core/models/models.dart';
import 'package:aquaverse_farmer_app/core/network/api_client.dart';
import 'package:aquaverse_farmer_app/core/providers/providers.dart';
import 'package:aquaverse_farmer_app/core/providers/shared_preferences_provider.dart';
import 'package:aquaverse_farmer_app/core/router/app_router.dart';
import 'package:aquaverse_farmer_app/core/sync/connectivity_service.dart';
import 'package:aquaverse_farmer_app/core/widget/pond_widget.dart';
import 'package:aquaverse_farmer_app/main.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

/// Set to a folder to write each checked screen there as a picture.
final _pictures = Platform.environment['SCREENSHOT_DIR'];

/// Real letter shapes, so that Tamil, Telugu and Hindi are measured at their
/// real width. Missing files only make the pictures less useful.
Future<void> loadFonts() async {
  // The tests run in <sdk>/bin/cache/artifacts/engine/<platform>/flutter_tester.
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final roboto = [
    for (final weight in const ['Regular', 'Medium', 'Bold'])
      '$sdk/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
  ];
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await load('Roboto', roboto);
  await load('MaterialIcons', ['$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  for (final script in const ['Tamil', 'Telugu', 'Devanagari']) {
    await load('Noto Sans $script', [
      for (final weight in const ['Regular', 'Medium', 'Bold'])
        '/usr/share/fonts/noto/NotoSans$script-$weight.ttf',
    ]);
  }
}

/// Records what the home screen would show.
class FakePondWidget implements PondWidget {
  final shown = <String>[];
  int added = 0;

  @override
  Future<void> show(AppDatabase db, String language) async => shown.add(language);

  @override
  Future<void> clear(String language) async => shown.add('cleared');

  @override
  Future<bool> canAdd() async => true;

  @override
  Future<void> add() async => added++;
}

class FakeSentPhotos implements SentPhotos {
  bool cleared = false;

  @override
  Future<void> keep(String id, File sent) async {}

  @override
  Future<File> open(String id, String url) async => throw const FileSystemException('no photo');

  @override
  Future<void> clear() async => cleared = true;
}

class FakeBatteryLimits implements BatteryLimits {
  const FakeBatteryLimits();

  @override
  Future<bool?> areOn() async => true;

  @override
  Future<void> openSettings() async {}
}

/// The whole app on top of a scripted server.
class AppHarness {
  AppHarness(this.tester, this.backend);

  final WidgetTester tester;
  final FakeBackend backend;
  late final AppDatabase db;
  late final ProviderContainer container;
  final widget = FakePondWidget();
  final photos = FakeSentPhotos();
  final _boundary = GlobalKey();

  static Future<AppHarness> start(
    WidgetTester tester, {
    required Reply Function(RequestOptions request, Object? body) onRequest,
    UserProfile? signedInAs,
    String language = 'en',
    bool dark = false,
    double textScale = 1,
    bool hasOnboarded = true,
  }) async {
    final app = AppHarness(tester, FakeBackend(onRequest));
    tester.view
      ..physicalSize = const Size(1080, 2220)
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    SharedPreferences.setMockInitialValues({
      'has_onboarded': hasOnboarded,
      'selected_language': language,
      'theme_mode': dark ? 'dark' : 'light',
    });
    final storage = memoryTokenStorage();
    if (signedInAs != null) {
      await storage.saveTokens(tokens('access', 'refresh'));
      await storage.saveProfile(signedInAs);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    app.db = AppDatabase.forTesting(NativeDatabase.memory());
    app.container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      tokenStorageProvider.overrideWithValue(storage),
      apiClientProvider.overrideWithValue(ApiClient(app.backend.dio())),
      dioProvider.overrideWithValue(app.backend.dio()),
      databaseProvider.overrideWithValue(app.db),
      legacyDatabaseProvider.overrideWithValue(() async => File('no-earlier-version')),
      connectivityProvider.overrideWith((_) => Stream.value(true)),
      pondWidgetProvider.overrideWithValue(app.widget),
      sentPhotosProvider.overrideWithValue(app.photos),
      batteryLimitsProvider.overrideWithValue(const FakeBatteryLimits()),
      onDeviceModelStatusProvider.overrideWith((_) async => OnDeviceModelStatus.unavailable),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: app.container,
      child: RepaintBoundary(key: app._boundary, child: const AquaVerseApp()),
    ));
    return app;
  }

  /// Lets the opening finish and the first sync arrive.
  Future<void> settle([Duration time = const Duration(seconds: 7)]) async {
    for (var i = 0; i < time.inMilliseconds; i += 250) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> open(String path, {bool push = false}) async {
    final router = container.read(routerProvider);
    if (push) {
      router.push(path).ignore();
    } else {
      router.go(path);
    }
    await settle(const Duration(seconds: 1));
  }

  String get location =>
      container.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

  Future<void> picture(String name) async {
    if (_pictures == null) return;
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = (element.widget as Image).image;
        if (image is! NetworkImage) await precacheImage(image, element);
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final boundary = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_pictures/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
    await tester.pump(const Duration(seconds: 1));
  }
}
