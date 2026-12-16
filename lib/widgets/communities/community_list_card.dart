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
                width: 96,
                height: 96,
                borderRadius: BorderRadius.circular(CluvoTheme.radiusMd),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            community.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CluvoTheme.body(
                              fontSize: 16.5,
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
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          color: CluvoTheme.muted,
                          height: 1.45,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (category.isNotEmpty) ...[
                          Flexible(child: AppTag(label: category)),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          '${formatMemberCount(community.memberCount)} members',
                          style: CluvoTheme.body(
                            fontSize: 11.5,
                            color: CluvoTheme.muted,
                            height: 1.3,
                          ),
                        ),
                        const Spacer(),
                        CommunityJoinButton(community: community),
                      ],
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
