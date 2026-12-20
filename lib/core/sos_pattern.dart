import 'dart:async';

/// Matches volume-key sequences against the configured SOS patterns.
///
/// A pattern is recognised only when the sequence is an *exact* match for the
/// whole pattern. Recognition is deferred for [confirmDelay] so that an extra
/// press can still cancel it: pressing the three keys of a 3-press pattern and
/// then a fourth key cancels the alert instead of starting another pattern.
class SosPatternMatcher {
  SosPatternMatcher({
    required this.patterns,
    required this.onMatch,
    this.onCancel,
    this.onProgress,
    this.confirmDelay = const Duration(milliseconds: 900),
    this.resetWindow = const Duration(milliseconds: 1600),
  });

  Map<String, List<String>> patterns;
  final void Function(String category) onMatch;
  final void Function()? onCancel;
  final void Function(List<String> sequence, String? matchedCategory)?
  onProgress;
  final Duration confirmDelay;
  final Duration resetWindow;

  final List<String> _sequence = [];
  Timer? _confirmTimer;
  Timer? _resetTimer;
  String? _pendingCategory;

  List<String> get sequence => List.unmodifiable(_sequence);

  void press(String direction) {
    if (direction != 'up' && direction != 'down') return;
    _confirmTimer?.cancel();
    _resetTimer?.cancel();

    _sequence.add(direction);
    // A pattern can never be longer than the longest configured sequence.
    final maxLength = patterns.values.fold<int>(
      0,
      (max, p) => p.length > max ? p.length : max,
    );
    if (_sequence.length > maxLength + 1) {
      _sequence.removeAt(0);
    }

    // 1. Exact match: wait a beat for a possible extra press that cancels it.
    for (final entry in patterns.entries) {
      if (entry.value.isNotEmpty && _equal(entry.value, _sequence)) {
        _pendingCategory = entry.key;
        onProgress?.call(sequence, entry.key);
        _confirmTimer = Timer(confirmDelay, () {
          final category = _pendingCategory;
          final matched =
              category != null &&
              patterns[category] != null &&
              _equal(patterns[category]!, _sequence);
          _clear();
          if (matched) onMatch(category);
        });
        return;
      }
    }

    // 2. Still a prefix of a longer pattern: keep collecting.
    final isPrefix = patterns.values.any(
      (pattern) =>
          pattern.length > _sequence.length && _startsWith(pattern, _sequence),
    );
    if (isPrefix) {
      onProgress?.call(sequence, null);
      _resetTimer = Timer(resetWindow, _clear);
      return;
    }

    // 3. Neither an exact match nor a valid prefix: cancel the attempt.
    _clear();
    onCancel?.call();
  }

  /// Clears any in-flight sequence, e.g. when the SOS sheet closes.
  void reset() => _clear();

  void dispose() {
    _confirmTimer?.cancel();
    _resetTimer?.cancel();
  }

  void _clear() {
    _confirmTimer?.cancel();
    _resetTimer?.cancel();
    _confirmTimer = null;
    _resetTimer = null;
    _pendingCategory = null;
    _sequence.clear();
  }

  static bool _equal(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _startsWith(List<String> pattern, List<String> prefix) {
    if (pattern.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (pattern[i] != prefix[i]) return false;
    }
    return true;
  }
}
