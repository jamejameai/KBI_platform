import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../menu/remote/menu_remote.dart';


/// Build-time configuration for remote AI product photo background removal.
///
/// When none of these `--dart-define` keys are provided, [AiImageService]
/// automatically uses the built-in offline studio white-background engine so
/// the feature works immediately without requiring external API keys.
class AiImageConfig {
  const AiImageConfig._();

  static const pythonStudioUrl =
      String.fromEnvironment('PYTHON_AI_STUDIO_URL');
  static const customEndpoint = String.fromEnvironment('AI_IMAGE_ENDPOINT');
  static const customApiKey = String.fromEnvironment('AI_IMAGE_API_KEY');
  static const removeBgApiKey = String.fromEnvironment('REMOVE_BG_API_KEY');
  static const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const geminiModel = String.fromEnvironment(
    'GEMINI_IMAGE_MODEL',
    defaultValue: 'gemini-2.5-flash-image',
  );

  static bool get hasCloudProvider =>
      pythonStudioUrl.isNotEmpty ||
      customEndpoint.isNotEmpty ||
      removeBgApiKey.isNotEmpty ||
      geminiApiKey.isNotEmpty;
}

enum AiImageBackend {
  pythonStudio,
  customEndpoint,
  removeBg,
  gemini,
  localStudio,
}

class AiImageResult {
  const AiImageResult({
    required this.pngBytes,
    required this.backend,
    required this.usedRemoteAi,
  });

  final Uint8List pngBytes;
  final AiImageBackend backend;
  final bool usedRemoteAi;
}

typedef AiImageProcessor = Future<AiImageResult> Function(Uint8List inputBytes);

typedef PythonStudioTransport = Future<({int statusCode, String contentType, Uint8List body})>
    Function(Uri uri, String jsonBody);

/// Cleans product photos into modern, crisp white-background studio images.
///
/// Prefers the trained Python PyTorch `ProductMatteNet` studio service when
/// available, then cloud endpoints (custom Edge Function, remove.bg, Gemini),
/// falling back to a fast built-in offline white-studio matting engine.
class AiImageService {
  AiImageService._();

  /// Optional override for widget/unit tests.
  static AiImageProcessor? testProcessor;

  /// Optional Python Studio URL override for tests.
  static String? testPythonStudioUrl;

  /// Optional HTTP transport override for deterministic offline tests.
  static PythonStudioTransport? testPythonStudioTransport;

  static Future<AiImageResult> cleanProductPhoto(Uint8List inputBytes) async {
    if (testProcessor != null) {
      return testProcessor!(inputBytes);
    }

    final pythonRes = await _tryPythonStudio(inputBytes);
    if (pythonRes != null) return pythonRes;

    if (AiImageConfig.customEndpoint.isNotEmpty) {
      final remote = await _tryCustomEndpoint(inputBytes);
      if (remote != null) return remote;
    }
    if (AiImageConfig.removeBgApiKey.isNotEmpty) {
      final remote = await _tryRemoveBg(inputBytes);
      if (remote != null) return remote;
    }
    if (AiImageConfig.geminiApiKey.isNotEmpty) {
      final remote = await _tryGemini(inputBytes);
      if (remote != null) return remote;
    }

    final localPng = await _cleanLocally(inputBytes);
    return AiImageResult(
      pngBytes: localPng,
      backend: AiImageBackend.localStudio,
      usedRemoteAi: false,
    );
  }

  // ----------------------------------------------------------------- remote AI

  static List<String> _pythonStudioCandidates() {
    if (testPythonStudioUrl != null) {
      return [testPythonStudioUrl!];
    }
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return const [];
    }
    if (AiImageConfig.pythonStudioUrl.isNotEmpty) {
      return [AiImageConfig.pythonStudioUrl];
    }
    final list = <String>[];
    if (RemoteConfig.apiUrl.isNotEmpty) {
      final base = RemoteConfig.apiUrl.replaceAll(RegExp(r'/+$'), '');
      list.add('$base/v1/clean-product');
      try {
        final u = Uri.parse(base);
        list.add('${u.scheme}://${u.host}:8765/v1/clean-product');
      } catch (_) {}
    }
    if (kDebugMode) {
      list.add('http://127.0.0.1:8765/v1/clean-product');
      if (Platform.isAndroid) {
        list.add('http://10.0.2.2:8765/v1/clean-product');
      }
    }
    return list;
  }

  static Future<AiImageResult?> _tryPythonStudio(Uint8List bytes) async {
    final urls = _pythonStudioCandidates();
    if (urls.isEmpty) return null;

    final payload = jsonEncode({
      'imageBase64': base64Encode(bytes),
      'background': '#FFFFFF',
      'task': 'remove_background_white_studio',
      'canvasSize': 1024,
      'tta': true,
    });

    for (final rawUrl in urls) {
      final uri = Uri.parse(rawUrl);
      if (testPythonStudioTransport != null) {
        try {
          final resp = await testPythonStudioTransport!(uri, payload);
          final parsed = _decodePythonResponse(
              resp.statusCode, resp.contentType, resp.body);
          if (parsed != null) return parsed;
        } catch (_) {}
        continue;
      }

      final client = HttpClient()
        ..connectionTimeout = const Duration(milliseconds: 650);
      try {
        final req = await client.postUrl(uri);
        req.headers.contentType = ContentType.json;
        req.write(payload);
        final res = await req.close().timeout(const Duration(seconds: 15));
        final body = await consolidateHttpResponse(res);
        final parsed = _decodePythonResponse(
          res.statusCode,
          res.headers.contentType?.mimeType ?? '',
          body,
        );
        if (parsed != null) return parsed;
      } catch (_) {
        // Ignore connection refused / timeout and try next backend or offline fallback.
      } finally {
        client.close(force: true);
      }
    }
    return null;
  }

  static AiImageResult? _decodePythonResponse(
    int statusCode,
    String contentType,
    Uint8List body,
  ) {
    if (statusCode < 200 || statusCode >= 300) return null;
    if (contentType.startsWith('image/')) {
      return AiImageResult(
        pngBytes: body,
        backend: AiImageBackend.pythonStudio,
        usedRemoteAi: true,
      );
    }
    final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final b64 = (json['imageBase64'] ?? json['image']) as String?;
    if (b64 == null || b64.isEmpty) return null;
    return AiImageResult(
      pngBytes: base64Decode(b64),
      backend: AiImageBackend.pythonStudio,
      usedRemoteAi: true,
    );
  }

  static Future<AiImageResult?> _tryCustomEndpoint(Uint8List bytes) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse(AiImageConfig.customEndpoint));
      req.headers.contentType = ContentType.json;
      if (AiImageConfig.customApiKey.isNotEmpty) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${AiImageConfig.customApiKey}',
        );
      }
      req.write(jsonEncode({
        'imageBase64': base64Encode(bytes),
        'task': 'remove_background_white_studio',
        'background': '#FFFFFF',
      }));
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await consolidateHttpResponse(res);
      final ct = res.headers.contentType?.mimeType ?? '';
      if (ct.startsWith('image/')) {
        return AiImageResult(
          pngBytes: body,
          backend: AiImageBackend.customEndpoint,
          usedRemoteAi: true,
        );
      }
      final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
      final b64 = (json['imageBase64'] ?? json['image']) as String?;
      if (b64 == null || b64.isEmpty) return null;
      return AiImageResult(
        pngBytes: base64Decode(b64),
        backend: AiImageBackend.customEndpoint,
        usedRemoteAi: true,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<AiImageResult?> _tryRemoveBg(Uint8List bytes) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req =
          await client.postUrl(Uri.parse('https://api.remove.bg/v1.0/removebg'));
      req.headers.set('X-Api-Key', AiImageConfig.removeBgApiKey);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'image_file_b64': base64Encode(bytes),
        'size': 'auto',
        'bg_color': 'ffffff',
        'format': 'png',
      }));
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await consolidateHttpResponse(res);
      return AiImageResult(
        pngBytes: body,
        backend: AiImageBackend.removeBg,
        usedRemoteAi: true,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<AiImageResult?> _tryGemini(Uint8List bytes) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/'
        '${AiImageConfig.geminiModel}:generateContent?key=${AiImageConfig.geminiApiKey}',
      );
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': 'Isolate the main retail product in this photo and '
                    'place it centered on a clean, modern, pure solid white '
                    '(#FFFFFF) studio background. Remove any cluttered '
                    'background objects, hands, or shadows while preserving '
                    'the product accurately with crisp studio lighting.',
              },
              {
                'inline_data': {
                  'mime_type': 'image/jpeg',
                  'data': base64Encode(bytes),
                },
              },
            ],
          },
        ],
      }));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = jsonDecode(utf8.decode(await consolidateHttpResponse(res)))
          as Map<String, dynamic>;
      final candidates = (body['candidates'] as List?) ?? const [];
      for (final c in candidates) {
        final parts =
            ((c as Map<String, dynamic>)['content']?['parts'] as List?) ??
                const [];
        for (final part in parts) {
          final map = part as Map<String, dynamic>;
          final inline =
              (map['inlineData'] ?? map['inline_data']) as Map<String, dynamic>?;
          final data = inline?['data'] as String?;
          if (data != null && data.isNotEmpty) {
            return AiImageResult(
              pngBytes: base64Decode(data),
              backend: AiImageBackend.gemini,
              usedRemoteAi: true,
            );
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<Uint8List> consolidateHttpResponse(
      HttpClientResponse res) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in res) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  // -------------------------------------------------------------- local studio

  /// Built-in offline studio cleanup:
  /// 1. Downscales large camera shots to <= 900px for crisp fast processing.
  /// 2. Removes messy/cluttered perimeter backgrounds using border-seeded
  ///    edge-aware flood matting + soft alpha feathering.
  /// 3. Centers & frames the product on a clean modern pure white (#FFFFFF)
  ///    square studio canvas with subtle contrast polish.
  static Future<Uint8List> _cleanLocally(Uint8List inputBytes) async {
    final codec = await ui.instantiateImageCodec(inputBytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    var image = frame.image;

    const maxDim = 900;
    if (image.width > maxDim || image.height > maxDim) {
      final scale = maxDim / max(image.width, image.height);
      final dstW = max(1, (image.width * scale).round());
      final dstH = max(1, (image.height * scale).round());
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromLTWH(0, 0, dstW.toDouble(), dstH.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
      final pic = recorder.endRecording();
      final resized = await pic.toImage(dstW, dstH);
      pic.dispose();
      image.dispose();
      image = resized;
    }

    final w = image.width;
    final h = image.height;
    final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (raw == null) {
      throw StateError('Failed to decode image pixels');
    }

    final srcBytes = raw.buffer.asUint8List();
    final processed = await Isolate.run(
      () => _processPixelsToSquareStudio(srcBytes, w, h),
    );

    final outImage = await _rgbaToImage(
      processed.rgba,
      processed.size,
      processed.size,
    );
    final pngData = await outImage.toByteData(format: ui.ImageByteFormat.png);
    outImage.dispose();
    if (pngData == null) {
      throw StateError('Failed to encode cleaned product image');
    }
    return pngData.buffer.asUint8List();
  }

  static Future<ui.Image> _rgbaToImage(
      Uint8List rgba, int width, int height) {
    final c = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      c.complete,
    );
    return c.future;
  }
}

class _StudioOutput {
  const _StudioOutput(this.rgba, this.size);
  final Uint8List rgba;
  final int size;
}

_StudioOutput _processPixelsToSquareStudio(Uint8List src, int w, int h) {
  final n = w * h;
  if (n == 0) return _StudioOutput(Uint8List(0), 0);

  // 1. Precompute grayscale luminance and Sobel edge magnitude.
  final lum = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final o = i * 4;
    lum[i] = (src[o] * 77 + src[o + 1] * 150 + src[o + 2] * 29) >> 8;
  }

  final edge = Uint16List(n);
  for (var y = 1; y < h - 1; y++) {
    final row = y * w;
    for (var x = 1; x < w - 1; x++) {
      final idx = row + x;
      final gx = -lum[idx - w - 1] +
          lum[idx - w + 1] -
          2 * lum[idx - 1] +
          2 * lum[idx + 1] -
          lum[idx + w - 1] +
          lum[idx + w + 1];
      final gy = -lum[idx - w - 1] -
          2 * lum[idx - w] -
          lum[idx - w + 1] +
          lum[idx + w - 1] +
          2 * lum[idx + w] +
          lum[idx + w + 1];
      edge[idx] = (gx.abs() + gy.abs()) >> 2;
    }
  }

  // 2. Estimate global border statistics from a thin outer band.
  var borderSumR = 0, borderSumG = 0, borderSumB = 0, borderCount = 0;
  final band = max(2, min(w, h) ~/ 24);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (y < band || y >= h - band || x < band || x >= w - band) {
        final o = (y * w + x) * 4;
        if (src[o + 3] > 20) {
          borderSumR += src[o];
          borderSumG += src[o + 1];
          borderSumB += src[o + 2];
          borderCount++;
        }
      }
    }
  }
  final bgR = borderCount == 0 ? 255 : borderSumR ~/ borderCount;
  final bgG = borderCount == 0 ? 255 : borderSumG ~/ borderCount;
  final bgB = borderCount == 0 ? 255 : borderSumB ~/ borderCount;

  // 3. Edge-aware border-seeded BFS flood fill to separate background from
  // foreground without cutting into interior product details.
  final bgMask = Uint8List(n);
  final visited = Uint8List(n);
  final queue = Int32List(n);
  var head = 0;
  var tail = 0;

  void seed(int idx) {
    if (visited[idx] == 1) return;
    visited[idx] = 1;
    bgMask[idx] = 1;
    queue[tail++] = idx;
  }

  for (var x = 0; x < w; x++) {
    seed(x);
    seed((h - 1) * w + x);
  }
  for (var y = 1; y < h - 1; y++) {
    seed(y * w);
    seed(y * w + (w - 1));
  }

  const stepThreshold = 30;
  const globalDriftThreshold = 78;
  const edgeStopThreshold = 42;

  int colorDist(int i1, int i2) {
    final a = i1 * 4;
    final b = i2 * 4;
    final dr = (src[a] - src[b]).abs();
    final dg = (src[a + 1] - src[b + 1]).abs();
    final db = (src[a + 2] - src[b + 2]).abs();
    return (dr * 3 + dg * 4 + db * 2) ~/ 9;
  }

  int distToGlobalBg(int idx) {
    final o = idx * 4;
    final dr = (src[o] - bgR).abs();
    final dg = (src[o + 1] - bgG).abs();
    final db = (src[o + 2] - bgB).abs();
    return (dr * 3 + dg * 4 + db * 2) ~/ 9;
  }

  while (head < tail) {
    final cur = queue[head++];
    final cx = cur % w;
    final cy = cur ~/ w;

    void tryNeighbor(int nx, int ny) {
      if (nx < 0 || nx >= w || ny < 0 || ny >= h) return;
      final next = ny * w + nx;
      if (visited[next] == 1) return;

      final o = next * 4;
      if (src[o + 3] < 24) {
        visited[next] = 1;
        bgMask[next] = 1;
        queue[tail++] = next;
        return;
      }

      if (edge[next] > edgeStopThreshold) return;
      final stepDist = colorDist(cur, next);
      final globalDist = distToGlobalBg(next);
      // Allow smooth propagation along similar surface tones or close to
      // overall background tone.
      if (stepDist <= stepThreshold &&
          (globalDist <= globalDriftThreshold || stepDist <= 14)) {
        visited[next] = 1;
        bgMask[next] = 1;
        queue[tail++] = next;
      }
    }

    tryNeighbor(cx + 1, cy);
    tryNeighbor(cx - 1, cy);
    tryNeighbor(cx, cy + 1);
    tryNeighbor(cx, cy - 1);
  }

  // 4. Compute soft alpha matte (0..255) with 2px feathering at boundaries.
  final alpha = Uint8List(n);
  var fgCount = 0;
  for (var i = 0; i < n; i++) {
    if (bgMask[i] == 0 && src[i * 4 + 3] > 20) {
      alpha[i] = src[i * 4 + 3];
      fgCount++;
    }
  }

  // Safety guard: if segmentation removed almost everything or almost nothing,
  // keep the whole product intact and still frame it cleanly on studio white.
  final fgRatio = fgCount / n;
  final useSegmentedMask = fgRatio >= 0.04 && fgRatio <= 0.96;

  if (useSegmentedMask) {
    // Feather boundary pixels adjacent to background for smooth anti-aliased
    // transitions onto pure white.
    final feathered = Uint8List.fromList(alpha);
    for (var y = 1; y < h - 1; y++) {
      final row = y * w;
      for (var x = 1; x < w - 1; x++) {
        final idx = row + x;
        if (alpha[idx] == 0) continue;
        var bgNeighbors = 0;
        if (bgMask[idx - 1] == 1) bgNeighbors++;
        if (bgMask[idx + 1] == 1) bgNeighbors++;
        if (bgMask[idx - w] == 1) bgNeighbors++;
        if (bgMask[idx + w] == 1) bgNeighbors++;
        if (bgNeighbors > 0) {
          // Soften edge alpha proportionally to neighboring background pixels.
          final factor = (4 - bgNeighbors * 0.55) / 4.0;
          feathered[idx] = (alpha[idx] * factor).round().clamp(0, 255);
        }
      }
    }
    alpha.setAll(0, feathered);
  } else {
    for (var i = 0; i < n; i++) {
      alpha[i] = src[i * 4 + 3];
    }
  }

  // 5. Tight foreground bounding box.
  var minX = w, minY = h, maxX = -1, maxY = -1;
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      if (alpha[row + x] > 32) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) {
    minX = 0;
    minY = 0;
    maxX = w - 1;
    maxY = h - 1;
  }

  final fgW = maxX - minX + 1;
  final fgH = maxY - minY + 1;

  // 6. Render centered onto a clean modern square pure-white (#FFFFFF) canvas
  // with crisp studio padding (~10% margin on the longest side).
  final canvasSize = max(600, min(900, (max(fgW, fgH) / 0.80).round()));
  final out = Uint8List(canvasSize * canvasSize * 4);
  out.fillRange(0, out.length, 255); // Pure white opaque RGBA (#FFFFFFFF)

  final targetSpan = canvasSize * 0.80;
  final scale = min(targetSpan / fgW, targetSpan / fgH);
  final dstW = max(1, (fgW * scale).round());
  final dstH = max(1, (fgH * scale).round());
  final offsetX = (canvasSize - dstW) ~/ 2;
  final offsetY = (canvasSize - dstH) ~/ 2;

  for (var dy = 0; dy < dstH; dy++) {
    final sy = (minY + (dy / dstH) * fgH).clamp(0.0, h - 1.001);
    final y0 = sy.floor();
    final fy = sy - y0;
    final y1 = min(h - 1, y0 + 1);

    final outRow = (offsetY + dy) * canvasSize;
    for (var dx = 0; dx < dstW; dx++) {
      final sx = (minX + (dx / dstW) * fgW).clamp(0.0, w - 1.001);
      final x0 = sx.floor();
      final fx = sx - x0;
      final x1 = min(w - 1, x0 + 1);

      final i00 = y0 * w + x0;
      final i10 = y0 * w + x1;
      final i01 = y1 * w + x0;
      final i11 = y1 * w + x1;

      final w00 = (1 - fx) * (1 - fy);
      final w10 = fx * (1 - fy);
      final w01 = (1 - fx) * fy;
      final w11 = fx * fy;

      final a = alpha[i00] * w00 +
          alpha[i10] * w10 +
          alpha[i01] * w01 +
          alpha[i11] * w11;
      if (a <= 1.0) continue;

      final t = (a / 255.0).clamp(0.0, 1.0);
      final r = src[i00 * 4] * w00 +
          src[i10 * 4] * w10 +
          src[i01 * 4] * w01 +
          src[i11 * 4] * w11;
      final g = src[i00 * 4 + 1] * w00 +
          src[i10 * 4 + 1] * w10 +
          src[i01 * 4 + 1] * w01 +
          src[i11 * 4 + 1] * w11;
      final b = src[i00 * 4 + 2] * w00 +
          src[i10 * 4 + 2] * w10 +
          src[i01 * 4 + 2] * w01 +
          src[i11 * 4 + 2] * w11;

      // Subtle modern studio brightness/contrast crispness + edge spill removal.
      int polish(double c, double bgCh) {
        final decontaminated =
            t >= 0.85 ? c : (c - (1.0 - t) * bgCh * 0.45).clamp(0.0, 255.0);
        final lifted =
            ((decontaminated - 128.0) * 1.05 + 131.0).clamp(0.0, 255.0);
        return (lifted * t + 255.0 * (1.0 - t)).round().clamp(0, 255);
      }

      final outIdx = (outRow + offsetX + dx) * 4;
      out[outIdx] = polish(r, bgR.toDouble());
      out[outIdx + 1] = polish(g, bgG.toDouble());
      out[outIdx + 2] = polish(b, bgB.toDouble());
      out[outIdx + 3] = 255;
    }
  }

  // Subtle natural studio contact shadow directly under the product base
  // without altering the pure #FFFFFF corners or upper studio field.
  final shadowCy = min(canvasSize - 18, offsetY + dstH + 2).toDouble();
  final shadowRx = max(16.0, dstW * 0.36);
  final shadowRy = max(5.0, dstH * 0.032);
  final sMinY = max(0, (shadowCy - shadowRy * 2.2).floor());
  final sMaxY = min(canvasSize - 1, (shadowCy + shadowRy * 2.2).ceil());
  final sMinX = max(0, ((canvasSize / 2.0) - shadowRx * 1.35).floor());
  final sMaxX =
      min(canvasSize - 1, ((canvasSize / 2.0) + shadowRx * 1.35).ceil());
  for (var y = sMinY; y <= sMaxY; y++) {
    final ny = (y - shadowCy) / shadowRy;
    final rowOff = y * canvasSize;
    for (var x = sMinX; x <= sMaxX; x++) {
      final idx = (rowOff + x) * 4;
      // Only shade untouched pure-white floor pixels.
      if (out[idx] != 255 || out[idx + 1] != 255 || out[idx + 2] != 255) {
        continue;
      }
      final nx = (x - canvasSize / 2.0) / shadowRx;
      final d2 = nx * nx + ny * ny;
      if (d2 >= 2.2) continue;
      final strength = exp(-d2 * 1.8) * 14.0;
      final v = (255.0 - strength).round().clamp(235, 255);
      out[idx] = v;
      out[idx + 1] = v;
      out[idx + 2] = v;
    }
  }

  return _StudioOutput(out, canvasSize);
}
