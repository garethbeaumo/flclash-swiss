import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/profiles/custom/custom.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'profile_detail.dart';

typedef _Usage = ({int used, int total, double share});

_Usage? _usageOf(Profile? profile) {
  final info = profile?.subscriptionInfo;
  if (info == null || info.total <= 0) {
    return null;
  }
  final used = info.upload + info.download;
  return (
    used: used,
    total: info.total,
    share: (used / info.total).clamp(0.0, 1.0).toDouble(),
  );
}

/// The profile's name and how much of its traffic is used.
String profileSummary(Profile profile) => [
  profile.realLabel,
  if (_usageOf(profile) case final usage?)
    '${dashboardTraffic(usage.used)} / ${dashboardTraffic(usage.total)}',
].join(' · ');

DateTime? _expiryOf(Profile? profile) {
  final expire = profile?.subscriptionInfo?.expire ?? 0;
  return expire > 0 ? DateTime.fromMillisecondsSinceEpoch(expire * 1000) : null;
}

int _daysLeft(DateTime expiry) =>
    math.max(0, expiry.difference(DateTime.now()).inDays);

String _expiryText(BuildContext context, DateTime expiry) =>
    context.appLocalizations.profileExpiresIn(expiry.show, _daysLeft(expiry));

void _openProfile(BuildContext context, Profile? profile) {
  switch (profile) {
    case null:
      showProfilesSheet(context);
    case Profile(type: ProfileType.custom, :final id):
      showCustomProfileSheet(context, id);
    case _:
      showProfileDetailSheet(context);
  }
}

const _nearlyUsedShare = 0.9;

String _sourceOf(BuildContext context, ProfileType type) => switch (type) {
  ProfileType.url => context.appLocalizations.remote,
  ProfileType.file => context.appLocalizations.local,
  ProfileType.custom => context.appLocalizations.custom,
};

/// The profile in use by name, over the share of its plan it has used and
/// the days it has left; red once either runs short.
class ProfilesCard extends ConsumerWidget {
  const ProfilesCard({super.key});

  static const _soonDays = 7;
  static const _bar = 4.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colors = DashboardColors.of(context);
    final profile = ref.watch(currentProfileProvider);
    final usage = _usageOf(profile);
    final expiry = _expiryOf(profile);
    final label = DashboardText.label(context);
    final start = switch ((profile, usage)) {
      (_, final usage?) =>
        '${dashboardTraffic(usage.used)} / ${dashboardTraffic(usage.total)}',
      (final profile?, null) =>
        profile.lastUpdateDate?.getLastUpdateTimeDesc(context) ?? '',
      _ => '',
    };
    final soon = expiry != null && _daysLeft(expiry) <= _soonDays;
    final end = switch ((profile, expiry)) {
      (_, final expiry?) => Tooltip(
        message: _expiryText(context, expiry),
        child: Text(
          appLocalizations.profileDaysLeft(_daysLeft(expiry)),
          maxLines: 1,
          style: soon ? label.copyWith(color: colors.stop) : label,
        ),
      ),
      (final profile?, null) => Text(
        _sourceOf(context, profile.type),
        maxLines: 1,
        style: label,
      ),
      _ => null,
    };
    return DashboardCard(
      semanticLabel: appLocalizations.profile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: appLocalizations.profile,
            onTap: () => showProfilesSheet(context),
          ),
          const SizedBox(height: 20),
          FocusRing(
            shape: AppShape.none,
            standsOff: true,
            child: InkWell(
              customBorder: AppShape.none,
              onTap: () => _openProfile(context, profile),
              child: EmojiText(
                profile?.realLabel ?? appLocalizations.addProfile,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.heading(context),
              ),
            ),
          ),
          if (usage != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: _bar,
              child: ColoredBox(
                color: colors.line,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: usage.share,
                  child: ColoredBox(
                    color: usage.share >= _nearlyUsedShare
                        ? colors.stop
                        : context.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
          if (profile != null) ...[
            const SizedBox(height: 12),
            Row(
              spacing: 16,
              children: [
                Expanded(
                  child: Text(
                    start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: usage == null
                        ? label
                        : label.copyWith(color: context.colorScheme.onSurface),
                  ),
                ),
                ?end,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class ProfileExpiryNotice extends ConsumerWidget {
  const ProfileExpiryNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final expiry = _expiryOf(profile);
    if (profile == null || expiry == null || _daysLeft(expiry) > 7) {
      return const SizedBox.shrink();
    }
    final localizations = context.appLocalizations;
    final colors = DashboardColors.of(context);
    final message = expiry.isBefore(DateTime.now())
        ? localizations.profileExpiredNotice(profile.realLabel)
        : localizations.profileExpiryNotice(
            profile.realLabel,
            _daysLeft(expiry),
          );
    final usage = _usageOf(profile);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        button: true,
        label: '$message, ${localizations.updateProfileAction}',
        excludeSemantics: true,
        child: FocusRing(
          shape: AppShape.none,
          standsOff: true,
          child: InkWell(
            customBorder: AppShape.none,
            onTap: () {
              if (profile.type == ProfileType.url) {
                syncProfile(ref, profile);
              } else {
                showProfileDetailSheet(context);
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.stop, width: 2)),
              ),
              child: Row(
                spacing: 16,
                children: [
                  SizedBox.square(
                    dimension: 8,
                    child: ColoredBox(color: colors.stop),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(message, style: DashboardText.value(context)),
                        if (usage != null)
                          Text(
                            '${localizations.usedShort} ${dashboardTraffic(usage.used)} / '
                            '${dashboardTraffic(usage.total)}',
                            style: DashboardText.label(context),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '${localizations.updateProfileAction} →',
                    style: DashboardText.value(context, color: colors.stop),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
