import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../core/models.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';

class PlayerScreen extends StatefulWidget {
  final String title;
  final String url;
  final String image;
  final String contentId;
  final String contentType; // live | movie | episode
  final bool isLive;
  final Map<String, String> headers;

  const PlayerScreen({
    super.key,
    required this.title,
    required this.url,
    this.image = '',
    this.contentId = '',
    this.contentType = 'movie',
    this.isLive = false,
    this.headers = const {},
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;
  bool _showControls = true;
  bool _isFullscreenLandscape = false;
  Timer? _hideTimer;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (widget.isLive) {
      _setLandscape(true);
    }
    _initPlayer();
  }

  Future<void> _setLandscape(bool landscape) async {
    _isFullscreenLandscape = landscape;
    if (landscape) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _initPlayer() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    await _controller?.dispose();
    _controller = null;

    try {
      final ctrl = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        httpHeaders: {
          'User-Agent':
              'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15',
          ...widget.headers,
        },
      );
      await ctrl.initialize().timeout(const Duration(seconds: 20));

      if (!widget.isLive && widget.contentId.isNotEmpty) {
        final savedMs = await StorageService.instance
            .getSavedPositionMs(widget.contentId, widget.contentType);
        if (savedMs != null && savedMs < ctrl.value.duration.inMilliseconds - 10000) {
          await ctrl.seekTo(Duration(milliseconds: savedMs));
        }
      }

      ctrl.addListener(_onPlayerUpdate);
      await ctrl.play();

      if (!mounted) {
        await ctrl.dispose();
        return;
      }

      setState(() {
        _controller = ctrl;
        _loading = false;
      });
      _restartHideTimer();
      _saveProgress();
      _saveTimer?.cancel();
      _saveTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _saveProgress(),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تشغيل هذا الرابط حالياً. قد يكون البث متوقفاً أو الصيغة غير مدعومة.';
      });
    }
  }

  void _onPlayerUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _saveProgress() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || widget.contentId.isEmpty) {
      return;
    }
    await StorageService.instance.saveWatchHistory(WatchHistoryItem(
      id: widget.contentId,
      type: widget.contentType,
      title: widget.title,
      image: widget.image,
      streamUrl: widget.url,
      positionMs: widget.isLive ? 0 : ctrl.value.position.inMilliseconds,
      durationMs: widget.isLive ? 0 : ctrl.value.duration.inMilliseconds,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _restartHideTimer();
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _saveProgress();
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final initialized = ctrl != null && ctrl.value.isInitialized;
    final isPlaying = initialized && ctrl.value.isPlaying;
    final isBuffering = initialized && ctrl.value.isBuffering;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (initialized)
              Center(
                child: AspectRatio(
                  aspectRatio: ctrl.value.aspectRatio > 0
                      ? ctrl.value.aspectRatio
                      : 16 / 9,
                  child: VideoPlayer(ctrl),
                ),
              ),
            if (_loading || isBuffering)
              const Center(
                child: CircularProgressIndicator(color: AppColors.accentSky),
              ),
            if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 54,
                        color: AppColors.accentRed,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _initPlayer,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('إعادة المحاولة'),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('رجوع'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            // Overlay Controls
            if (_showControls && _error == null)
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB3000000),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0xCC000000),
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      // Top Bar
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white),
                            ),
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (widget.isLive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.classicRed,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'مباشر',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            IconButton(
                              onPressed: () {
                                _setLandscape(!_isFullscreenLandscape);
                                setState(() {});
                              },
                              icon: Icon(
                                _isFullscreenLandscape
                                    ? Icons.screen_lock_portrait_rounded
                                    : Icons.screen_rotation_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      // Center Controls
                      if (initialized)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!widget.isLive)
                              IconButton(
                                iconSize: 36,
                                color: Colors.white,
                                onPressed: () {
                                  final target = ctrl.value.position -
                                      const Duration(seconds: 10);
                                  ctrl.seekTo(target < Duration.zero
                                      ? Duration.zero
                                      : target);
                                  _restartHideTimer();
                                },
                                icon: const Icon(Icons.replay_10_rounded),
                              ),
                            const SizedBox(width: 24),
                            IconButton(
                              iconSize: 56,
                              color: Colors.white,
                              onPressed: () {
                                if (isPlaying) {
                                  ctrl.pause();
                                } else {
                                  ctrl.play();
                                }
                                _restartHideTimer();
                              },
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_filled_rounded,
                              ),
                            ),
                            const SizedBox(width: 24),
                            if (!widget.isLive)
                              IconButton(
                                iconSize: 36,
                                color: Colors.white,
                                onPressed: () {
                                  final target = ctrl.value.position +
                                      const Duration(seconds: 10);
                                  ctrl.seekTo(target > ctrl.value.duration
                                      ? ctrl.value.duration
                                      : target);
                                  _restartHideTimer();
                                },
                                icon: const Icon(Icons.forward_10_rounded),
                              ),
                          ],
                        ),
                      const Spacer(),
                      // Bottom Seek Bar
                      if (initialized && !widget.isLive)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Row(
                            children: [
                              Text(
                                _fmt(ctrl.value.position),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12),
                              ),
                              Expanded(
                                child: VideoProgressIndicator(
                                  ctrl,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  colors: const VideoProgressColors(
                                    playedColor: AppColors.accentSky,
                                    bufferedColor: Colors.white30,
                                    backgroundColor: Colors.white12,
                                  ),
                                ),
                              ),
                              Text(
                                _fmt(ctrl.value.duration),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
