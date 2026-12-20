import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:google_generative_ai/google_generative_ai.dart';

import '../config/env_config.dart';
import '../models/checkpoint.dart';
import '../models/geo_point.dart';
import 'location_service.dart';
import 'street_view_service.dart';

/// 照合の最終判定。
enum VerificationDecision { passed, retry }

/// 2段階ゲートと救済判定の結果。
class VerificationResult {
  const VerificationResult({
    required this.decision,
    required this.matchPercent,
    required this.feedback,
    required this.distanceMeters,
    required this.headingDelta,
    required this.stage1Passed,
    required this.usedAi,
    required this.rescued,
  });

  final VerificationDecision decision;
  final int matchPercent;
  final String feedback;
  final double distanceMeters;
  final double headingDelta;
  final bool stage1Passed;
  final bool usedAi;
  final bool rescued;

  bool get passed => decision == VerificationDecision.passed;
}

/// 位置・方角ゲート、Gemini照合、救済判定。
class VerificationService {
  const VerificationService({
    this.streetViewService = const StreetViewService(),
  });

  final StreetViewService streetViewService;

  static const stage1DistanceMeters = 20.0;
  static const stage1HeadingDegrees = 45.0;
  static const rescueDistanceMeters = 10.0;
  static const rescueHeadingDegrees = 20.0;
  static const aiPassScore = 70;

  Future<VerificationResult> verify({
    required Checkpoint target,
    required LocationFix fix,
    required double? heading,
    required Uint8List capturedBytes,
    bool forceStage1Pass = false,
    bool forceRetry = false,
  }) async {
    final distance = LocationService.distanceMeters(
      GeoPoint(fix.latitude, fix.longitude),
      GeoPoint(target.latitude, target.longitude),
    );
    final headingDelta = heading == null
        ? 180.0
        : headingDifference(heading, target.heading);
    final stage1Passed =
        forceStage1Pass ||
        (distance <= stage1DistanceMeters &&
            heading != null &&
            headingDelta <= stage1HeadingDegrees);

    if (forceRetry || !stage1Passed) {
      return VerificationResult(
        decision: VerificationDecision.retry,
        matchPercent: 0,
        feedback: _stage1Hint(distance, heading, headingDelta),
        distanceMeters: distance,
        headingDelta: headingDelta,
        stage1Passed: false,
        usedAi: false,
        rescued: false,
      );
    }

    final ai = await _compareWithGeminiGuarded(
      target: target,
      capturedBytes: capturedBytes,
    );
    if (ai == null) {
      return VerificationResult(
        decision: VerificationDecision.passed,
        matchPercent: 100,
        feedback: '位置と方角が一致したため通過にしました',
        distanceMeters: distance,
        headingDelta: headingDelta,
        stage1Passed: true,
        usedAi: false,
        rescued: false,
      );
    }

    if (ai.score >= aiPassScore) {
      return VerificationResult(
        decision: VerificationDecision.passed,
        matchPercent: ai.score,
        feedback: ai.comment,
        distanceMeters: distance,
        headingDelta: headingDelta,
        stage1Passed: true,
        usedAi: true,
        rescued: false,
      );
    }

    final rescued =
        distance <= rescueDistanceMeters &&
        headingDelta <= rescueHeadingDegrees;
    if (rescued) {
      return VerificationResult(
        decision: VerificationDecision.passed,
        matchPercent: ai.score,
        feedback: '画像は少しずれていますが、位置と方角が近いので通過にしました',
        distanceMeters: distance,
        headingDelta: headingDelta,
        stage1Passed: true,
        usedAi: true,
        rescued: true,
      );
    }

    return VerificationResult(
      decision: VerificationDecision.retry,
      matchPercent: ai.score,
      feedback: ai.comment.isEmpty ? '建物を枠の中央に入れてみましょう。' : ai.comment,
      distanceMeters: distance,
      headingDelta: headingDelta,
      stage1Passed: true,
      usedAi: true,
      rescued: false,
    );
  }

  static double headingDifference(double a, double b) {
    final delta = (a - b).abs() % 360;
    return delta > 180 ? 360 - delta : delta;
  }

  String _stage1Hint(double distance, double? heading, double headingDelta) {
    if (distance > stage1DistanceMeters) {
      return 'もう少しチェックポイントに近づいてから撮影してください。';
    }
    if (heading == null) {
      return '方角が取れません。端末を目標の景色へ向けてください。';
    }
    if (headingDelta > stage1HeadingDegrees) {
      return '同じ方角から、建物を枠に入れてください。';
    }
    return '建物を枠の中央に入れてみましょう。';
  }

  Future<_AiMatch?> _compareWithGemini({
    required Checkpoint target,
    required Uint8List capturedBytes,
  }) async {
    final apiKey = EnvConfig.geminiApiKey;
    final targetUrl = streetViewService.imageUrl(target);
    if (apiKey.isEmpty || targetUrl == null || capturedBytes.isEmpty) {
      return null;
    }

    try {
      final targetBytes = await _download(targetUrl);
      if (targetBytes == null || targetBytes.isEmpty) {
        return null;
      }
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.2,
        ),
      );
      final capturedMime =
          capturedBytes.length >= 8 &&
              capturedBytes[0] == 0x89 &&
              capturedBytes[1] == 0x50
          ? 'image/png'
          : 'image/jpeg';
      final response = await model
          .generateContent([
            Content.multi([
              TextPart(_prompt),
              DataPart('image/jpeg', targetBytes),
              DataPart(capturedMime, capturedBytes),
            ]),
          ])
          .timeout(const Duration(seconds: 8));
      return _parseAi(response.text);
    } on Object {
      return null;
    }
  }

  Future<_AiMatch?> _compareWithGeminiGuarded({
    required Checkpoint target,
    required Uint8List capturedBytes,
  }) {
    return _compareWithGemini(
      target: target,
      capturedBytes: capturedBytes,
    ).timeout(const Duration(seconds: 9), onTimeout: () => null);
  }

  Future<Uint8List?> _download(String url) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200) {
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } on Object {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  _AiMatch? _parseAi(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    var text = raw.trim();
    if (text.startsWith('```')) {
      text = text
          .replaceAll(RegExp(r'^```(?:json)?'), '')
          .replaceAll('```', '');
    }
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      return null;
    }
    final scoreValue = decoded['score'] ?? decoded['match'] ?? decoded['一致度'];
    final commentValue =
        decoded['comment'] ?? decoded['feedback'] ?? decoded['コメント'] ?? '';
    final score = switch (scoreValue) {
      num value => value.round().clamp(0, 100),
      String value => int.tryParse(value)?.clamp(0, 100),
      _ => null,
    };
    if (score == null) {
      return null;
    }
    return _AiMatch(score: score, comment: commentValue.toString());
  }
}

class _AiMatch {
  const _AiMatch({required this.score, required this.comment});

  final int score;
  final String comment;
}

const _prompt = '''
1枚目は目標のStreet View、2枚目はユーザーが撮影した写真です。
全体の構図が多少ずれていても、特徴的な建物・看板・地形が写っていれば一致度を高くしてください。
次のJSONだけを返してください。
{"score": 0から100の整数, "comment": "短い日本語のフィードバック"}
''';
