import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Opens the frosted glass "Update available" bottom sheet for [release].
Future<void> showUpdateSheet(
  BuildContext context,
  WidgetRef ref, {
  required UpdateRelease release,
  required VoidCallback onSnooze,
  required VoidCallback onPendingInstall,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.bw.sheetBg,
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BwRadius.sheetTopBorder,
    ),
    builder: (ctx) => _UpdateSheetContent(
      release: release,
      onSnooze: onSnooze,
      onPendingInstall: onPendingInstall,
    ),
  );
}

class _UpdateSheetContent extends ConsumerStatefulWidget {
  const _UpdateSheetContent({
    required this.release,
    required this.onSnooze,
    required this.onPendingInstall,
  });

  final UpdateRelease release;
  final VoidCallback onSnooze;
  final VoidCallback onPendingInstall;

  @override
  ConsumerState<_UpdateSheetContent> createState() =>
      _UpdateSheetContentState();
}

class _UpdateSheetContentState extends ConsumerState<_UpdateSheetContent> {
  bool _downloading = false;
  double _progress = 0.0;
  String? _error;
  bool _needsInstallPermission = false;

  Future<void> _startUpdate() async {
    if (_downloading) return;
    final updater = ref.read(updateServiceProvider);

    setState(() {
      _downloading = true;
      _progress = 0.0;
      _error = null;
      _needsInstallPermission = false;
    });

    try {
      final File apk = await updater.downloadApk(
        widget.release,
        onProgress: (value) {
          if (mounted) {
            setState(() => _progress = value);
          }
        },
      );

      final canInstall = await updater.platform.canInstallPackages();
      if (!canInstall) {
        if (!mounted) return;
        widget.onPendingInstall();
        setState(() {
          _downloading = false;
          _needsInstallPermission = true;
        });
        await updater.platform.openInstallSettings();
        return;
      }

      final launched = await updater.platform.installApk(apk.path);
      if (!launched) {
        if (!mounted) return;
        setState(() {
          _downloading = false;
          _error = 'Could not open the Android installer. Try again.';
        });
        return;
      }

      // Do NOT delete the cached APK immediately after launching the installer;
      // Android's package installer reads it asynchronously. Stale APKs are
      // cleaned up on app startup and before the next download.
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      final detail = switch (e) {
        TimeoutException _ => 'Download timed out. Try again.',
        SocketException _ => 'No internet connection. Try again.',
        PlatformException pe =>
          pe.message?.trim().isNotEmpty == true
              ? pe.message!.trim()
              : 'Could not open the Android installer. Try again.',
        FormatException fe => fe.message,
        HttpException he => he.message,
        _ => 'Download failed. Check your connection and try again.',
      };
      setState(() {
        _downloading = false;
        _error = detail;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final r = widget.release;
    final notesMaxHeight = MediaQuery.sizeOf(context).height * 0.30;
    final percent = (_progress * 100).round().clamp(0, 100);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          BwSpace.l,
          BwSpace.s,
          BwSpace.l,
          BwSpace.l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: BwSpace.m),
                decoration: BoxDecoration(
                  color: p.fgMuted,
                  borderRadius: BwRadius.pillBorder,
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.glassFill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.glassBorder, width: 1),
                  ),
                  child: Icon(Icons.download_rounded, color: p.fg, size: 22),
                ),
                const SizedBox(width: BwSpace.s),
                Expanded(
                  child: Wrap(
                    spacing: BwSpace.s,
                    runSpacing: BwSpace.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Update available', style: BwType.bodyStrong(p.fg)),
                      if (r.isPreRelease)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: BwSpace.s,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: p.glassFill,
                            borderRadius: BwRadius.pillBorder,
                            border: Border.all(color: p.glassBorder, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: KnockAccents.busyOrange,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Pre-release',
                                style: BwType.captionStrong(p.fgSecondary),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Close update sheet',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.glassFill,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.glassBorder, width: 1),
                      ),
                      child: Icon(Icons.close_rounded, color: p.fg, size: 18),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: BwSpace.m),
            Text('${KnockBrand.appName} v${r.version}', style: BwType.display(p.fg)),
            const SizedBox(height: BwSpace.xxs),
            Text(
              '${r.formattedSize} · ${r.tagName}',
              style: BwType.monoMeta(p.fgMuted),
            ),
            const SizedBox(height: BwSpace.m),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: notesMaxHeight),
              child: GlassCard(
                radius: BwRadius.tile,
                padding: const EdgeInsets.all(BwSpace.m),
                child: SingleChildScrollView(
                  child: Text(r.notes, style: BwType.body(p.fgSecondary)),
                ),
              ),
            ),
            if (_needsInstallPermission) ...[
              const SizedBox(height: BwSpace.m),
              GlassCard(
                radius: BwRadius.control,
                padding: const EdgeInsets.all(BwSpace.m),
                child: Text(
                  'Android needs your permission to install updates from PinHere. '
                  'Enable it in Settings and return here to finish installing.',
                  style: BwType.body(p.fg),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: BwSpace.m),
              Semantics(
                liveRegion: true,
                child: GlassCard(
                  radius: BwRadius.control,
                  padding: const EdgeInsets.all(BwSpace.m),
                  child: Text(_error!, style: BwType.body(p.fg)),
                ),
              ),
            ],
            const SizedBox(height: BwSpace.l),
            if (_downloading)
              Container(
                height: BwSpace.buttonHeight,
                decoration: BoxDecoration(
                  color: p.glassFill,
                  borderRadius: BwRadius.pillBorder,
                  border: Border.all(color: p.glassBorder, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _progress.clamp(0.0, 1.0),
                        heightFactor: 1.0,
                        child: ColoredBox(color: p.primaryBtnBg),
                      ),
                    ),
                    Text(
                      'Downloading $percent%',
                      style: BwType.bodyStrong(
                        _progress > 0.5 ? p.primaryBtnFg : p.fg,
                      ),
                    ),
                  ],
                ),
              )
            else
              BwButton(
                label: _error != null ? 'Try again' : 'Update now',
                onPressed: _startUpdate,
              ),
            const SizedBox(height: BwSpace.s),
            BwButton(
              label: 'Open on GitHub',
              variant: BwButtonVariant.secondary,
              onPressed: () =>
                  ref.read(updateServiceProvider).platform.openUrl(r.htmlUrl),
            ),
            const SizedBox(height: BwSpace.s),
            TextButton(
              onPressed: () {
                widget.onSnooze();
                Navigator.of(context).pop();
              },
              child: Text('Later', style: BwType.bodyStrong(p.fgMuted)),
            ),
          ],
        ),
      ),
    );
  }
}
