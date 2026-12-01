import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../provider/theme_provider.dart';
import '../question_categories.dart';
import '../questions_model.dart';

/// Colours for the share image, taken from the app theme the user has
/// selected so shared cards match what they see in the app.
class SharePalette {
  final Color backgroundTop;
  final Color backgroundBottom;
  final Color card;
  final Color ink;
  final Color inkSoft;

  const SharePalette({
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.card,
    required this.ink,
    required this.inkSoft,
  });

  /// Signature (parchment) look — used when no theme is available.
  static const SharePalette signature = SharePalette(
    backgroundTop: Color(0xFFF7F3EA),
    backgroundBottom: Color(0xFFEDE3CF),
    card: Color(0xB8FFFFFF),
    ink: Color(0xFF2C2B28),
    inkSoft: Color(0xFF6B6760),
  );

  factory SharePalette.fromTheme(ThemeData theme) {
    final custom = theme.extension<CustomThemeExtension>();
    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final ink = custom?.fontColor ??
        theme.textTheme.bodyMedium?.color ??
        (isDark ? Colors.white : const Color(0xFF2C2B28));
    return SharePalette(
      backgroundTop: bg,
      // Subtle vertical gradient: a little darker (light themes) or lighter
      // (dark themes) towards the bottom.
      backgroundBottom:
          Color.lerp(bg, isDark ? Colors.white : Colors.black, 0.06)!,
      card: isDark
          ? Color.lerp(bg, Colors.white, 0.08)!
          : Colors.white.withValues(alpha: 0.72),
      ink: ink,
      inkSoft: ink.withValues(alpha: 0.62),
    );
  }
}

/// Renders a question as a 1080×1920 (9:16) image sized for Instagram /
/// WhatsApp / TikTok stories, and opens the share sheet.
///
/// Drawn directly on a canvas (not a screenshot of the screen), so the
/// result looks the same regardless of theme, device size or what else is
/// on screen.
class ShareImageService {
  ShareImageService._();

  static const double _width = 1080;
  static const double _height = 1920;
  static const double _sidePadding = 110;

  static const String websiteLabel = 'catharsis.cards';
  static const String websiteUrl = 'https://catharsis.cards';

  /// Renders [question] and opens the share sheet.
  ///
  /// [label] is a small heading above the question (e.g. "Question of the
  /// day"); defaults to the question's category.
  /// [origin] anchors the share popover on iPad (required there; harmless on
  /// iPhone). Pass the share button's global rect.
  static Future<void> shareQuestion(
    Question question, {
    String? label,
    Rect? origin,
    SharePalette palette = SharePalette.signature,
  }) async {
    final bytes = await renderQuestion(question, label: label, palette: palette);
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/catharsis_question_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: 'What would you answer? Find more questions at $websiteUrl',
        sharePositionOrigin: origin,
      ),
    );
  }

  /// Returns the PNG bytes of the story image for [question].
  static Future<List<int>> renderQuestion(
    Question question, {
    String? label,
    SharePalette palette = SharePalette.signature,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _width, _height));

    // ── Background ───────────────────────────────────────────────────────
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _width, _height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, _height),
          [palette.backgroundTop, palette.backgroundBottom],
        ),
    );

    final categoryColor = QuestionCategories.getCategoryColor(question.category);

    // Soft category-coloured glow behind the question.
    canvas.drawCircle(
      const Offset(_width * 0.5, _height * 0.47),
      520,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(_width * 0.5, _height * 0.47),
          520,
          [categoryColor.withValues(alpha: 0.18), categoryColor.withValues(alpha: 0)],
        ),
    );

    // ── Card ─────────────────────────────────────────────────────────────
    const cardRect = Rect.fromLTWH(70, 330, _width - 140, 1160);
    final cardRRect = RRect.fromRectAndRadius(cardRect, const Radius.circular(56));
    canvas.drawRRect(
      cardRRect.shift(const Offset(0, 18)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
    );
    canvas.drawRRect(cardRRect, Paint()..color = palette.card);

    // ── Heading (category or custom label) ───────────────────────────────
    final heading = (label ?? question.category).toUpperCase();
    final headingPainter = _text(
      heading,
      TextStyle(
        fontSize: 34,
        letterSpacing: 5,
        fontWeight: FontWeight.w600,
        color: palette.inkSoft,
      ),
      maxWidth: cardRect.width - 120,
    );
    final headingY = cardRect.top + 110;
    final dotRadius = 11.0;
    final headingRowWidth = dotRadius * 2 + 22 + headingPainter.width;
    final headingX = (_width - headingRowWidth) / 2;
    canvas.drawCircle(
      Offset(headingX + dotRadius, headingY + headingPainter.height / 2),
      dotRadius,
      Paint()..color = categoryColor,
    );
    headingPainter.paint(canvas, Offset(headingX + dotRadius * 2 + 22, headingY));

    // ── Question text — largest font size that fits the card ─────────────
    final textMaxWidth = _width - _sidePadding * 2 - 40;
    final textMaxHeight = cardRect.height - 360;
    TextPainter questionPainter;
    double fontSize = 92;
    do {
      questionPainter = _text(
        question.text,
        TextStyle(
          fontFamily: 'Runtime',
          fontSize: fontSize,
          height: 1.22,
          color: palette.ink,
        ),
        maxWidth: textMaxWidth,
        align: TextAlign.center,
      );
      fontSize -= 4;
    } while (questionPainter.height > textMaxHeight && fontSize > 36);

    final textTop = cardRect.top +
        180 +
        math.max(0.0, (textMaxHeight - questionPainter.height) / 2);
    questionPainter.paint(
      canvas,
      Offset((_width - questionPainter.width) / 2, textTop),
    );

    // ── Footer: logo + website ───────────────────────────────────────────
    final logo = await _loadImage('assets/images/catharsis_word_only.png');
    const logoWidth = 440.0;
    final logoHeight = logoWidth * logo.height / logo.width;
    final logoRect = Rect.fromLTWH(
      (_width - logoWidth) / 2,
      cardRect.bottom + 130,
      logoWidth,
      logoHeight,
    );
    canvas.drawImageRect(
      logo,
      Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
      logoRect,
      Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = ColorFilter.mode(palette.ink, BlendMode.srcIn),
    );

    final sitePainter = _text(
      websiteLabel,
      TextStyle(fontSize: 34, letterSpacing: 2, color: palette.inkSoft),
      maxWidth: _width,
    );
    sitePainter.paint(
      canvas,
      Offset((_width - sitePainter.width) / 2, logoRect.bottom + 34),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(_width.toInt(), _height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  static TextPainter _text(
    String text,
    TextStyle style, {
    required double maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  static Future<ui.Image> _loadImage(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }

  /// Global rect of the widget behind [key], for the iPad share popover.
  static Rect? originFromKey(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}
