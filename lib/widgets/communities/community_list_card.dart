import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme.dart';
import '../../utils.dart' show formatMemberCount;
import '../ui/app_chip.dart';
import '../ui/heart_button.dart';
import 'community_image.dart';
import 'community_join_button.dart';

/// The white community row used on the Communities tab: photo on the left,
/// name / description / category + member count, heart and Join pill.
class CommunityListCard extends StatelessWidget {
  const CommunityListCard({super.key, required this.community});

  final Community community;

  @override
  Widget build(BuildContext context) {
    final description = community.description?.trim() ?? '';
    final category = community.category?.trim() ?? '';
    final city = community.city?.trim() ?? '';
    // Always two reserved lines (space placeholder when empty) so cards
    // without a description do not collapse shorter than their neighbours.
    final blurb = description.isNotEmpty
        ? description
        : (city.isNotEmpty ? city : ' ');

    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/communities/${community.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CommunityImage(
                community: community,
                width: CluvoTheme.fit(context, 72, 96),
                height: CluvoTheme.fit(context, 72, 96),
                borderRadius: BorderRadius.circular(CluvoTheme.radiusMd),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reserve two title lines (and at least the 32 px heart
                    // height) so every card starts from the same baseline and
                    // long names stay readable on narrow screens / large text.
                    SizedBox(
                      height: math.max(
                        32.0,
                        CluvoTheme.lineBoxHeight(
                          context,
                          16,
                          1.3,
                          lines: 2,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              community.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CluvoTheme.body(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: CluvoTheme.ink,
                                height: 1.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AppHeartButton(
                            type: wishlistCommunity,
                            id: community.id,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: CluvoTheme.lineBoxHeight(
                        context,
                        14,
                        1.45,
                        lines: 2,
                      ),
                      child: Text(
                        blurb,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 14,
                          color: CluvoTheme.muted,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Fixed two-row footer: category + member count on row 1
                    // (both ellipsize instead of wrapping), Join on row 2.
                    // That keeps every card the same height regardless of a
                    // long category name.
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // At large text give the member count a bit more of
                        // the row so "1 member" stays whole.
                        final tagFraction =
                            CluvoTheme.effectiveTextScale(context) > 1.15
                            ? 0.42
                            : 0.55;
                        final tagMax = (constraints.maxWidth * tagFraction)
                            .clamp(0.0, 120.0);
                        // Fixed row height (tag line + its 6 px vertical
                        // padding) so a card without a category keeps the
                        // same footer height as one that has a tag.
                        return SizedBox(
                          height:
                              CluvoTheme.lineBoxHeight(context, 12, 1.3) + 6,
                          child: Row(
                            children: [
                              if (category.isNotEmpty) ...[
                                AppTag(label: category, maxWidth: tagMax),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Text(
                                  '${formatMemberCount(community.memberCount)} '
                                  '${community.memberCount == 1 ? 'member' : 'members'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CluvoTheme.body(
                                    fontSize: 12,
                                    color: CluvoTheme.muted,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CommunityJoinButton(community: community),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
