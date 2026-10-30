import 'package:flutter/material.dart';

import '../../core/announcements.dart';

enum AnnouncementDecision { primary, later, suppress }

/// Short, bounded content panel. Image loading is optional and never delays
/// the sheet or the rest of Home.
Future<AnnouncementDecision?> showAnnouncementPanel(
  BuildContext context,
  InAppAnnouncement notice, {
  required String language,
  required bool reduceMotion,
}) => showModalBottomSheet<AnnouncementDecision>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  isDismissible: notice.dismissible,
  enableDrag: notice.dismissible,
  showDragHandle: notice.dismissible,
  sheetAnimationStyle: reduceMotion ? AnimationStyle.noAnimation : null,
  builder: (sheet) => PopScope(
    canPop: notice.dismissible,
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24, 12, 24, 24 + MediaQuery.viewInsetsOf(sheet).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (notice.imageUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.network(
                    notice.imageUrl!,
                    height: 160,
                    fit: BoxFit.cover,
                    cacheWidth: (MediaQuery.sizeOf(sheet).width *
                            MediaQuery.devicePixelRatioOf(sheet))
                        .clamp(320.0, 1600.0)
                        .round(),
                    excludeFromSemantics: true,
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : SizedBox(
                          height: 160,
                          child: Center(child: Icon(
                            announcementIcon(notice.icon, notice.type),
                            size: 32,
                          )),
                        ),
                    errorBuilder: (_, _, _) => SizedBox(
                      height: 160,
                      child: Center(child: Icon(
                        announcementIcon(notice.icon, notice.type),
                        size: 32,
                      )),
                    ),
                  ),
                )
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Theme.of(sheet).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      announcementIcon(notice.icon, notice.type),
                      color: Theme.of(sheet).colorScheme.onPrimaryContainer,
                      size: 28,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Semantics(
                header: true,
                child: Text(
                  notice.localizedTitle(language),
                  style: Theme.of(sheet).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                notice.localizedMessage(language),
                style: Theme.of(sheet).textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () =>
                    Navigator.of(sheet).pop(AnnouncementDecision.primary),
                child: Text(notice.primaryButtonText ??
                    announcementLabel(language, 'open')),
              ),
              if (notice.dismissible) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () =>
                      Navigator.of(sheet).pop(AnnouncementDecision.later),
                  child: Text(notice.secondaryButtonText ??
                      announcementLabel(language, 'later')),
                ),
              ],
              if (notice.allowDontShowAgain) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () =>
                      Navigator.of(sheet).pop(AnnouncementDecision.suppress),
                  child: Text(announcementLabel(language, 'hide')),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  ),
);

IconData announcementIcon(String? icon, AnnouncementType type) =>
    switch (icon) {
      'spark' => Icons.auto_awesome_rounded,
      'gift' => Icons.card_giftcard_rounded,
      'calendar' => Icons.event_rounded,
      'warning' => Icons.info_outline_rounded,
      'news' => Icons.campaign_outlined,
      _ => switch (type) {
        AnnouncementType.reward => Icons.card_giftcard_rounded,
        AnnouncementType.event => Icons.event_rounded,
        AnnouncementType.maintenance => Icons.info_outline_rounded,
        AnnouncementType.promotion => Icons.local_offer_outlined,
        AnnouncementType.update => Icons.auto_awesome_rounded,
        AnnouncementType.information => Icons.campaign_outlined,
      },
    };
