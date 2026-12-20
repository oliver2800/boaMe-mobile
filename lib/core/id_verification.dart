import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// Outcome of an on-device ID check. Assistive only — never blocks sign-up.
class IdVerificationResult {
  IdVerificationResult({
    required this.ocrText,
    required this.idMatched,
    required this.idConfidence,
    required this.nameMatchedCount,
    required this.nameTotalCount,
    required this.extractedId,
    this.error,
  });

  final String ocrText;
  final bool idMatched;
  final double idConfidence; // 0..1
  final int nameMatchedCount;
  final int nameTotalCount;
  final String extractedId;
  final String? error;

  bool get hasError => error != null;
  bool get nameFullyMatched =>
      nameTotalCount > 0 && nameMatchedCount == nameTotalCount;
  bool get namePartiallyMatched => nameMatchedCount > 0;

  String get summary {
    if (hasError) return 'Could not read the ID: $error';
    final parts = <String>[];
    if (idMatched) {
      parts.add('ID number matched');
    } else if (extractedId.isNotEmpty) {
      parts.add('ID number not matched (read: $extractedId)');
    } else {
      parts.add('ID number not found in document');
    }
    if (nameTotalCount > 0) {
      if (nameFullyMatched) {
        parts.add('name matched');
      } else if (namePartiallyMatched) {
        parts.add('name partially matched ($nameMatchedCount/$nameTotalCount)');
      } else {
        parts.add('name not matched');
      }
    }
    return parts.join(' · ');
  }
}

/// Runs on-device OCR on [file] and compares against the typed fields.
/// Returns null on web (ML Kit unavailable) or if [file] has no usable path.
Future<IdVerificationResult?> verifyIdDocument(
  XFile file, {
  String firstName = '',
  String lastName = '',
  String nationalId = '',
}) async {
  if (kIsWeb) return null;
  final path = file.path;
  if (path.isEmpty) return null;

  TextRecognizer? recognizer;
  try {
    recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final input = InputImage.fromFilePath(path);
    final recognized = await recognizer.processImage(input);
    final text = recognized.text;
    if (text.trim().isEmpty) {
      return IdVerificationResult(
        ocrText: '',
        idMatched: false,
        idConfidence: 0,
        nameMatchedCount: 0,
        nameTotalCount: _nameTokens(firstName, lastName).length,
        extractedId: '',
        error: 'No text detected. Try a clearer photo.',
      );
    }

    final normalizedTypedId = _normalizeId(nationalId);
    final candidates = _extractIdCandidates(text);
    String bestExtracted = '';
    bool matched = false;
    double confidence = 0;
    if (normalizedTypedId.isNotEmpty) {
      for (final c in candidates) {
        final n = _normalizeId(c);
        if (n.isEmpty) continue;
        final dist = _levenshtein(n, normalizedTypedId);
        final maxLen =
            n.length > normalizedTypedId.length ? n.length : normalizedTypedId.length;
        final sim = maxLen == 0 ? 0.0 : 1.0 - dist / maxLen;
        if (sim > confidence) {
          confidence = sim;
          bestExtracted = c;
        }
        if (dist <= 2 && (n.length - normalizedTypedId.length).abs() <= 2) {
          matched = true;
        }
      }
      if (candidates.isEmpty && text.contains(nationalId.trim())) {
        matched = true;
        confidence = 1.0;
        bestExtracted = nationalId.trim();
      }
    }

    final tokens = _nameTokens(firstName, lastName);
    int matchedCount = 0;
    final lowerText = text.toLowerCase();
    for (final t in tokens) {
      if (t.length < 2) continue;
      if (lowerText.contains(t.toLowerCase())) {
        matchedCount++;
      } else {
        // fuzzy: check if any OCR word is within edit distance 2
        for (final word in text.split(RegExp(r'\s+'))) {
          if (word.length < 2) continue;
          if (_levenshtein(word.toLowerCase(), t.toLowerCase()) <= 2) {
            matchedCount++;
            break;
          }
        }
      }
    }

    return IdVerificationResult(
      ocrText: text,
      idMatched: matched,
      idConfidence: confidence.clamp(0.0, 1.0),
      nameMatchedCount: matchedCount,
      nameTotalCount: tokens.length,
      extractedId: bestExtracted,
    );
  } catch (e) {
    return IdVerificationResult(
      ocrText: '',
      idMatched: false,
      idConfidence: 0,
      nameMatchedCount: 0,
      nameTotalCount: _nameTokens(firstName, lastName).length,
      extractedId: '',
      error: e.toString(),
    );
  } finally {
    await recognizer?.close();
  }
}

List<String> _nameTokens(String first, String last) {
  return [...first.trim().split(RegExp(r'\s+')), ...last.trim().split(RegExp(r'\s+'))]
      .where((s) => s.isNotEmpty)
      .toList();
}

String _normalizeId(String value) {
  return value.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
}

/// Pulls plausible ID-number candidates out of OCR text.
List<String> _extractIdCandidates(String text) {
  final out = <String>[];
  // Ghana Card style: GHA-123456789-0
  for (final m in RegExp(r'\bGHA[- ]?\d{6,12}[- ]?\d?\b', caseSensitive: false)
      .allMatches(text)) {
    out.add(m.group(0)!);
  }
  // Generic: 2-4 letters + 6-12 digits (with optional separators)
  for (final m in RegExp(r'\b[A-Za-z]{2,4}[- ]\d{6,12}[- ]?\d?\b')
      .allMatches(text)) {
    out.add(m.group(0)!);
  }
  // Long digit runs (8+ digits) possibly an ID
  for (final m in RegExp(r'\b\d{8,15}\b').allMatches(text)) {
    out.add(m.group(0)!);
  }
  // De-dupe
  final seen = <String>{};
  return out.where((s) => seen.add(s)).toList();
}

int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final prev = List<int>.generate(b.length + 1, (i) => i);
  final curr = List<int>.filled(b.length + 1, 0);
  for (int i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (int j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      curr[j] = [prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
    }
    for (int j = 0; j <= b.length; j++) {
      prev[j] = curr[j];
    }
  }
  return prev[b.length];
}