import 'dart:async';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:huji_app/api/api_manager.dart';
import 'package:huji_app/api/models/autoclip/clip_models.dart';
import 'package:huji_app/api/models/autoclip/permission_models.dart';
import 'package:huji_app/api/models/autoclip/video_models.dart';
import 'package:huji_app/constants/app_setting_constants.dart';
import 'package:huji_app/models/task.dart';
import 'package:huji_app/models/upload.dart';
import 'package:huji_app/models/video.dart';
import 'package:huji_app/pages/clip/apple_clip_style.dart';
import 'package:huji_app/pages/clip/autoclip_config_widget.dart';
import 'package:huji_app/pages/clip/record_and_clip_page.dart';
import 'package:huji_app/router/app_router.dart';
import 'package:huji_app/router/modules/main.dart';
import 'package:huji_app/services/multipart_uploader.dart';
import 'package:huji_app/store/task/task_manager.dart';
import 'package:huji_app/store/video.dart';
import 'package:huji_app/utils/debounce/throttles.dart';
import 'package:huji_app/utils/logger_utils.dart';
import 'package:huji_app/utils/video_utils.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';

class VideoEditConfigPage extends StatefulWidget {
  final RawVideoRecord rawVideoRecord;

  const VideoEditConfigPage({super.key, required this.rawVideoRecord});

  @override
  State<VideoEditConfigPage> createState() => _VideoEditConfigPageState();
}

class _VideoEditConfigPageState extends State<VideoEditConfigPage> {
  late VideoClipConfigReqVo configValues;

  // API 相关状态
  bool isUploading = false;
  bool isProcessing = false;
  String? uploadStatus;
  String? processStatus;
  double uploadProgress = 0.0;

  // 本地剪辑相关状态
  bool isLocalProcessing = false;
  VideoSegmentDetectTask? _currentLocalTask;

  // 应用设置相关状态
  bool _enableCloudClip = true; // 默认启用云端剪辑
  bool _isLoadingSettings = true;

  // 节流器
  final Throttler _uploadThrottler = Throttler(
    tag: 'autoclip_upload',
    duration: const Duration(seconds: 2),
  );
  final Throttler _localClipThrottler = Throttler(
    tag: 'autoclip_local_clip',
    duration: const Duration(seconds: 2),
  );

  VideoPlayerController? videoPlayerController;
  ChewieController? chewieController;
  Chewie? playerWidget;
  bool _isInitialized = false;
  late RawVideoRecord rawRecord;

  @override
  void initState() {
    super.initState();
    rawRecord = widget.rawVideoRecord;
    configValues = rawRecord.videoClipConfigReqVo;

    // 只有在已有视频模式下才初始化视频播放器
    if (rawRecord.clipMode == ClipMode.existingVideo &&
        rawRecord.filePath != null) {
      initPlayer(rawRecord.filePath!);
    }

    // 加载应用设置
    _loadAppSettings();
  }

  Future<void> _loadAppSettings() async {
    try {
      final enableCloudClip = await Api.appSetting.getSettingValueAsBoolean(
        AppSettingCodes.enableCloudClip,
      );
      if (mounted) {
        setState(() {
          _enableCloudClip = enableCloudClip;
          _isLoadingSettings = false;
        });
      }
    } catch (e) {
      // 如果加载失败，使用默认值
      if (mounted) {
        setState(() {
          _enableCloudClip = true;
          _isLoadingSettings = false;
        });
      }
    }
  }

  String _getSportTypeTitle() {
    switch (rawRecord.sportType) {
      case SportType.pingpong:
        return '乒乓球视频自动剪辑';
      case SportType.badminton:
        return '羽毛球视频自动剪辑';
    }
  }

  void _onConfigChanged(VideoClipConfigReqVo newConfig) {
    setState(() {
      configValues = newConfig;
    });
  }

  void initPlayer(String path) {
    chewieController?.dispose();
    videoPlayerController?.dispose();

    videoPlayerController = VideoPlayerController.file(File(path));
    chewieController = ChewieController(
      videoPlayerController: videoPlayerController!,
      autoPlay: false,
      looping: false,
    );

    playerWidget = Chewie(controller: chewieController!);
    videoPlayerController!.initialize().then((_) {
      if (!mounted) return;
      setState(() {
        _isInitialized = true;
      });
    });
  }

  @override
  void dispose() {
    _uploadThrottler.dispose();
    _localClipThrottler.dispose();
    chewieController?.dispose();
    videoPlayerController?.dispose();
    super.dispose();
  }

  Future<void> _uploadAndProcessVideo() async {
    // 检查是否有云端剪辑权限
    try {
      final hasPermission = await Api.permission.checkPermission(
        PermissionEnum.remoteClip.code,
      );
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('无法使用云端剪辑功能'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('打开云端剪辑功能失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    // 根据选择的类型执行不同的操作
    if (rawRecord.clipMode == ClipMode.recordAndClip) {
      _navigateToRecordAndClip();
      return;
    }

    final selectedVideoFile = await _getSelectedVideoFileOrNotify();
    if (selectedVideoFile == null) {
      return;
    }
    if (!mounted) return;

    // 已有视频剪辑的云端处理
    setState(() {
      isProcessing = true;
      processStatus = '正在创建任务...';
    });

    try {
      final fileName = selectedVideoFile.path.split('/').last;

      VideoClipConfigReqVo config = configValues;

      UploadTask uploadTask = await MultipartUploader().createUploadTask(
        filePath: selectedVideoFile.path,
        fileName: fileName,
      );

      final clipTask = VideoClipTask(
        id: Uuid().v4(),
        name: fileName,
        videoPath: selectedVideoFile.path,
        outputPath: '',
        clipConfig: config,
        image: rawRecord.thumbnailPath,
        uploadTaskId: uploadTask.id,
        autoDownload: false,
        sportType: rawRecord.sportType,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );

      await TaskStorage().addAndAsyncProcessTask(clipTask);

      await _convertRawToProcessRecord(clipTask.id);

      _showSnackBar('视频剪辑任务已创建，正在跳转到任务页面...');

      if (mounted) {
        appRouter.go('${MainRoute.mainTask}?clipTaskId=${clipTask.id}');
      }
    } catch (e, stackTrace) {
      setState(() {
        isProcessing = false;
        processStatus = '创建任务失败';
      });
      AppLogger().e('创建任务失败: $e', stackTrace);
      _showSnackBar('创建任务失败: $e');
    }
  }

  Future<void> _convertRawToProcessRecord(String taskId) async {
    final queryRawRecord = await LocalVideoStorage().findById(rawRecord.id);
    if (queryRawRecord != null && queryRawRecord is RawVideoRecord) {
      await LocalVideoStorage().update(rawRecord.id, (record) {
        final rawRecord = record as RawVideoRecord;
        final processRecord = ProcessVideoRecord(
          id: rawRecord.id,
          processStatus: LocalVideoProcessStatusEnum.processing,
          sportType: rawRecord.sportType,
          filePath: rawRecord.filePath,
          thumbnailPath: rawRecord.thumbnailPath,
          clipMode: rawRecord.clipMode,
          videoClipConfigReqVo: rawRecord.videoClipConfigReqVo,
          taskId: taskId,
        );
        return processRecord;
      });
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _navigateToRecordAndClip() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RecordAndClipPage(
          sportType: rawRecord.sportType,
          config: configValues,
        ),
      ),
    );
  }

  Future<File?> _getSelectedVideoFileOrNotify() async {
    final filePath = rawRecord.filePath;
    if (filePath == null || filePath.isEmpty) {
      _showSnackBar('请先选择视频文件');
      return null;
    }

    final file = File(filePath);
    if (!await file.exists()) {
      if (!mounted) return null;
      _showSnackBar('视频文件不存在或无法访问');
      return null;
    }

    return file;
  }

  /// 执行本地视频剪辑
  Future<void> _runLocalVideoClip() async {
    // 根据选择的类型执行不同的操作
    if (rawRecord.clipMode == ClipMode.recordAndClip) {
      _navigateToRecordAndClip();
      return;
    }

    final selectedVideoFile = await _getSelectedVideoFileOrNotify();
    if (selectedVideoFile == null) {
      return;
    }
    if (!mounted) return;

    // 已有视频剪辑的本地处理
    try {
      setState(() {
        isLocalProcessing = true;
      });

      _currentLocalTask = await _startLocalClipTask(selectedVideoFile);

      // 显示成功提示
      _showSnackBar('本地视频剪辑任务已创建，正在跳转到任务页面...');

      // 直接跳转到任务页面，并传递任务ID
      if (mounted) {
        appRouter.go(
          '${MainRoute.mainTask}?clipTaskId=${_currentLocalTask!.id}',
        );
      }
    } catch (e, stackTrace) {
      setState(() {
        isLocalProcessing = false;
      });
      AppLogger().e('本地视频剪辑失败: $e', stackTrace);
      _showSnackBar('本地视频剪辑失败: $e');
    }
  }

  /// 启动本地剪辑任务
  Future<VideoSegmentDetectTask> _startLocalClipTask(
    File selectedVideoFile,
  ) async {
    final taskId = Uuid().v4();
    EdittingVideoRecord edittingRecord = EdittingVideoRecord(
      id: Uuid().v4(),
      processStatus: LocalVideoProcessStatusEnum.processing,
      sportType: rawRecord.sportType,
      filePath: selectedVideoFile.path,
      thumbnailPath: rawRecord.thumbnailPath,
      clipMode: rawRecord.clipMode,
      allMatchSegments: [],
      favoritesMatchSegments: [],
    );

    final videoBaseInfo = await VideoUtils.getVideoBaseInfo(
      selectedVideoFile.path,
    );

    await LocalVideoStorage().add(edittingRecord);
    final task = VideoSegmentDetectTask(
      id: taskId,
      total: (videoBaseInfo.duration * 1000).toInt(),
      edittingRecordId: edittingRecord.id,
      name: '本地视频剪辑',
      image: rawRecord.thumbnailPath,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      videoPath: selectedVideoFile.path,
      sportType: rawRecord.sportType,
      clipConfig: configValues,
      frameStreamId: null,
      detectedTime: _currentLocalTask?.detectedTime ?? 0.0,
    );

    await TaskStorage().addAndAsyncProcessTask(task);
    await LocalVideoStorage().removeById(rawRecord.id);
    return task;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ClipAppleStyle.pageBackground,
      appBar: AppBar(
        backgroundColor: ClipAppleStyle.pageBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            CupertinoIcons.chevron_back,
            color: ClipAppleStyle.primaryBlue,
          ),
          onPressed: () {
            Throttles.throttle(
              'autoclip_back',
              const Duration(milliseconds: 500),
              () => context.pop(),
            );
          },
        ),
        title: Text(
          _getSportTypeTitle(),
          style: const TextStyle(
            color: ClipAppleStyle.label,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          if (rawRecord.clipMode == ClipMode.existingVideo)
            _buildVideoPreviewSection()
          else
            _buildRecordingModeHeader(),
          Expanded(
            child: VideoConfigWidget(
              sportType: rawRecord.sportType,
              initialValues: configValues,
              onConfigChanged: _onConfigChanged,
            ),
          ),
          _buildBottomActionBar(),
        ],
      ),
    );
  }

  Widget _buildVideoPreviewSection() {
    final fileName = rawRecord.filePath?.split('/').last ?? '未选择视频';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ClipAppleStyle.separator),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _isInitialized && playerWidget != null
                    ? playerWidget!
                    : _buildPlaceholder(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const IosIconBadge(
                icon: Icons.movie_creation_rounded,
                color: ClipAppleStyle.primaryBlue,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClipAppleStyle.captionStyle.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingModeHeader() {
    return IosGroupedSection(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              const IosIconBadge(
                icon: Icons.videocam_rounded,
                color: ClipAppleStyle.purple,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('边拍边剪', style: ClipAppleStyle.headlineStyle),
                    SizedBox(height: 3),
                    Text(
                      '开始后会打开相机并实时识别比赛回合。',
                      style: ClipAppleStyle.captionStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActionBar() {
    final isBusy = isUploading || isProcessing || isLocalProcessing;

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: ClipAppleStyle.separator, width: 0.5),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isUploading || isProcessing || isLocalProcessing)
                _buildProcessingStatus(),
              if (_isLoadingSettings)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CupertinoActivityIndicator(radius: 12),
                )
              else
                Row(
                  children: [
                    if (_enableCloudClip) ...[
                      Expanded(
                        child: _buildActionButton(
                          title: isUploading
                              ? '上传中'
                              : isProcessing
                              ? '处理中'
                              : rawRecord.clipMode == ClipMode.recordAndClip
                              ? '云端边拍'
                              : '云端剪辑',
                          badge: '更快',
                          icon: Icons.cloud_upload_rounded,
                          color: ClipAppleStyle.purple,
                          disabled: isBusy,
                          onPressed: () {
                            _uploadThrottler.call(_uploadAndProcessVideo);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _buildActionButton(
                        title: isLocalProcessing
                            ? '创建中'
                            : rawRecord.clipMode == ClipMode.recordAndClip
                            ? '本地边拍'
                            : '本地剪辑',
                        icon: Icons.offline_bolt_rounded,
                        color: ClipAppleStyle.green,
                        disabled: isBusy,
                        onPressed: () {
                          _localClipThrottler.call(_runLocalVideoClip);
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProcessingStatus() {
    final statusText = isUploading
        ? uploadStatus ?? '正在上传视频...'
        : isProcessing
        ? processStatus ?? '正在创建云端任务...'
        : '正在创建本地剪辑任务...';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ClipAppleStyle.pageBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ClipAppleStyle.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CupertinoActivityIndicator(radius: 9),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusText,
                  style: ClipAppleStyle.captionStyle.copyWith(
                    color: ClipAppleStyle.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (isUploading && uploadProgress > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: uploadProgress,
                minHeight: 5,
                backgroundColor: ClipAppleStyle.separator,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  ClipAppleStyle.primaryBlue,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String title,
    required IconData icon,
    required Color color,
    required bool disabled,
    required VoidCallback onPressed,
    String? badge,
  }) {
    return SizedBox(
      height: 54,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        color: color,
        disabledColor: ClipAppleStyle.tertiaryLabel,
        borderRadius: BorderRadius.circular(14),
        onPressed: disabled ? null : onPressed,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 19),
                const SizedBox(width: 7),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (badge != null)
              Positioned(
                top: 5,
                right: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: double.infinity,
      color: const Color(0xFF1C1C1E),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.video_library_rounded, size: 42, color: Colors.white54),
          SizedBox(height: 8),
          Text(
            '视频加载中...',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
