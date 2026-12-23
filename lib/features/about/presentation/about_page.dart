import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_info/app_info.dart';
import '../../../core/app_info/update_checker.dart';
import '../../../core/glass/glass_surface.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/circle_icon_button.dart';
import '../../../shared/widgets/icon_plate.dart';
import '../../../shared/widgets/pressable.dart';

/// 关于页：版本信息、源码仓库、开源授权与手动检查更新。
class AboutPage extends ConsumerStatefulWidget {
  const AboutPage({super.key});

  @override
  ConsumerState<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends ConsumerState<AboutPage> {
  bool _checking = false;
  bool _failed = false;
  UpdateCheckResult? _result;
  int _requestId = 0;

  Future<void> _checkForUpdates() async {
    if (_checking) return;
    final requestId = ++_requestId;
    setState(() {
      _checking = true;
      _failed = false;
      _result = null;
    });
    try {
      final info = await ref.read(appInfoProvider.future);
      final result = await ref.read(updateCheckerProvider).check(info.version);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _checking = false;
        _result = result;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _checking = false;
        _failed = true;
      });
    }
  }

  Future<void> _copyReleaseLink(String url, AppStrings strings) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.updateLinkCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = AppStrings.of(context);
    final infoAsync = ref.watch(appInfoProvider);
    final version = infoAsync.asData?.value.label ?? strings.loading;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      semanticLabel: strings.aboutTitle,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/profile');
                        }
                      },
                      size: 40,
                      background: colors.cardSurface,
                      border: colors.cardBorder,
                      foreground: colors.textPrimary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.aboutTitle,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            strings.aboutHint,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          Icons.local_movies_rounded,
                          size: 30,
                          color: colors.onAccent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'chisa',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        strings.tagline,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Divider(color: colors.cardBorder),
                      const SizedBox(height: 12),
                      _AboutInfoRow(
                        label: strings.versionLabel,
                        value: version,
                        valueKey: const Key('about-version-value'),
                      ),
                      const SizedBox(height: 12),
                      _AboutInfoRow(
                        label: strings.natureLabel,
                        value: strings.natureValue,
                      ),
                      const SizedBox(height: 12),
                      _AboutInfoRow(
                        label: strings.contentLabel,
                        value: strings.contentValue,
                      ),
                      const SizedBox(height: 12),
                      _AboutInfoRow(
                        label: strings.repositoryLabel,
                        value: strings.repositoryValue,
                        valueKey: const Key('about-repository-value'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _SectionHeading(strings.updateSection),
                const SizedBox(height: 10),
                GlassSurface(
                  material: GlassMaterial.thin,
                  backdrop: false,
                  radius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconPlate(
                            icon: Icons.system_update_rounded,
                            size: 36,
                            iconSize: 18,
                            borderRadius: BorderRadius.circular(12),
                            iconColor: colors.onGlassSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.checkUpdate,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  strings.checkUpdateHint,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const Key('check-update-button'),
                          onPressed: _checking ? null : _checkForUpdates,
                          icon: _checking
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colors.onAccent,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            _checking
                                ? strings.checkingUpdate
                                : strings.checkUpdate,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: colors.onAccent,
                            disabledBackgroundColor: colors.accent.withValues(
                              alpha: 0.45,
                            ),
                            disabledForegroundColor: colors.onAccent.withValues(
                              alpha: 0.85,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (_checking) ...[
                        const SizedBox(height: 10),
                        Text(
                          strings.checkingUpdate,
                          key: const Key('update-status-text'),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textTertiary,
                          ),
                        ),
                      ] else if (_failed) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: colors.accentSoft,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                strings.updateFailed,
                                key: const Key('update-status-text'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colors.accentSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (_result != null) ...[
                        const SizedBox(height: 12),
                        if (_result!.hasUpdate)
                          _UpdateAvailableCard(
                            result: _result!,
                            strings: strings,
                            onCopy: () =>
                                _copyReleaseLink(_result!.releaseUrl, strings),
                          )
                        else
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 17,
                                color: colors.accentSoft,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  strings.updateUpToDate(
                                    _result!.latestVersion,
                                  ),
                                  key: const Key('update-up-to-date'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _SectionHeading(strings.aboutInfoSection),
                const SizedBox(height: 10),
                Pressable(
                  key: const Key('about-licenses'),
                  onTap: () {
                    showLicensePage(
                      context: context,
                      applicationName: 'chisa',
                      applicationVersion: version,
                    );
                  },
                  scale: 0.98,
                  semanticLabel: strings.licensesLabel,
                  semanticHint: strings.licensesHint,
                  excludeChildSemantics: true,
                  child: GlassSurface(
                    material: GlassMaterial.thin,
                    backdrop: false,
                    radius: 24,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        IconPlate(
                          icon: Icons.description_outlined,
                          size: 36,
                          iconSize: 18,
                          borderRadius: BorderRadius.circular(12),
                          iconColor: colors.onGlassSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.licensesLabel,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                strings.licensesHint,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'chisa · ${strings.tagline}',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 0.8,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: colors.textSecondary,
      ),
    );
  }
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: colors.textTertiary)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _UpdateAvailableCard extends StatelessWidget {
  const _UpdateAvailableCard({
    required this.result,
    required this.strings,
    required this.onCopy,
  });

  final UpdateCheckResult result;
  final AppStrings strings;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      key: const Key('update-available'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.new_releases_outlined,
                size: 18,
                color: colors.accentSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.updateAvailable(result.latestVersion),
                  key: const Key('update-available-title'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _AboutInfoRow(
            label: strings.updateCurrentLabel,
            value: result.currentVersion,
            valueKey: const Key('update-current-version'),
          ),
          const SizedBox(height: 6),
          _AboutInfoRow(
            label: strings.updateLatestLabel,
            value: result.latestVersion,
            valueKey: const Key('update-latest-version'),
          ),
          if (result.releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              strings.releaseNotesLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              result.releaseNotes,
              key: const Key('update-release-notes'),
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: colors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            result.releaseUrl,
            key: const Key('update-release-url'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: colors.textTertiary),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('copy-update-link'),
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: Text(strings.copyUpdateLink),
              style: TextButton.styleFrom(
                foregroundColor: colors.accentSoft,
                textStyle: const TextStyle(fontSize: 11.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
