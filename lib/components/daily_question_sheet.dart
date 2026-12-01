import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/app_state_provider.dart';
import '../provider/theme_provider.dart';
import '../question_categories.dart';
import '../questions_model.dart';
import '../services/share_image_service.dart';
import 'reflection_bottom_sheet.dart';

/// Bottom sheet shown when the user opens the app from a
/// "Question of the day" notification.
///
/// Offers to reflect on the question (saves it to Saved and opens the
/// reflection editor) or to share it as a story image.
Future<void> showDailyQuestionSheet(
  BuildContext context,
  WidgetRef ref,
  Question question,
) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UncontrolledProviderScope(
      container: ProviderScope.containerOf(context),
      child: _DailyQuestionSheet(question: question, parentContext: context),
    ),
  );
}

class _DailyQuestionSheet extends ConsumerWidget {
  final Question question;
  final BuildContext parentContext;
  const _DailyQuestionSheet({required this.question, required this.parentContext});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final customTheme = theme.extension<CustomThemeExtension>();
    final fontColor =
        customTheme?.fontColor ?? theme.textTheme.bodyMedium?.color ?? Colors.black87;
    final bgColor =
        customTheme?.preferenceModalBackgroundColor ?? theme.scaffoldBackgroundColor;
    final categoryColor = QuestionCategories.getCategoryColor(question.category);
    final shareKey = GlobalKey();

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
          28, 14, 28, 28 + MediaQuery.of(context).padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: fontColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'QUESTION OF THE DAY',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 2.4,
              fontWeight: FontWeight.w600,
              color: fontColor.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: categoryColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                question.category,
                style: TextStyle(fontSize: 13, color: fontColor.withValues(alpha: 0.7)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            question.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Runtime',
              fontSize: 24,
              height: 1.3,
              color: fontColor,
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                // Reflections live on saved cards, so save it first.
                final notifier = ref.read(cardStateProvider.notifier);
                final alreadyLiked = ref.read(cardStateProvider).likedQuestions.any(
                    (q) => q.text == question.text && q.category == question.category);
                if (!alreadyLiked) notifier.toggleLiked(question);
                Navigator.of(context).pop();
                showReflectionSheet(parentContext, ref, question);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: fontColor,
                foregroundColor: bgColor,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Write a reflection',
                style: TextStyle(fontFamily: 'Runtime', fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              key: shareKey,
              onPressed: () async {
                HapticFeedback.lightImpact();
                final size = MediaQuery.of(context).size;
                final origin = ShareImageService.originFromKey(shareKey) ??
                    Rect.fromCenter(
                        center: Offset(size.width / 2, size.height / 2),
                        width: 1,
                        height: 1);
                try {
                  await ShareImageService.shareQuestion(
                    question,
                    label: 'Question of the day',
                    origin: origin,
                    palette: SharePalette.fromTheme(Theme.of(context)),
                  );
                } catch (e) {
                  debugPrint('[QOTD] share failed: $e');
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: fontColor,
                side: BorderSide(color: fontColor.withValues(alpha: 0.3)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Share',
                style: TextStyle(fontFamily: 'Runtime', fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
