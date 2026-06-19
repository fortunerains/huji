import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:huji_app/models/video.dart';
import 'package:huji_app/pages/clip/apple_clip_style.dart';
import 'package:huji_app/router/modules/clip.dart';
import 'package:huji_app/store/video.dart';
import 'package:huji_app/utils/debounce/throttles.dart';
import '../../../../models/task.dart';
import 'bloc/video_clip_progress_dialog_bloc.dart';
import 'bloc/video_clip_progress_dialog_event.dart';
import 'bloc/video_clip_progress_dialog_state.dart';

class VideoClipProgressDialog extends StatefulWidget {
  final Task task;

  const VideoClipProgressDialog({super.key, required this.task});

  @override
  State<VideoClipProgressDialog> createState() =>
      _VideoClipProgressDialogState();
}

class _VideoClipProgressDialogState extends State<VideoClipProgressDialog> {
  late final VideoClipProgressDialogBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = VideoClipProgressDialogBloc(task: widget.task);
    // 发送初始化事件
    _bloc.add(const VideoClipProgressDialogInitializeEvent());
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  String _getStatusText(TaskStatusEnum status) {
    switch (status) {
      case TaskStatusEnum.pending:
        return '等待中';
      case TaskStatusEnum.processing:
        return '处理中';
      case TaskStatusEnum.completed:
        return '已完成';
      case TaskStatusEnum.failed:
        return '失败';
      case TaskStatusEnum.paused:
        return '暂停';
      case TaskStatusEnum.cancelled:
        return '已取消';
    }
  }

  Color _getStatusColor(TaskStatusEnum status) {
    switch (status) {
      case TaskStatusEnum.pending:
        return ClipAppleStyle.orange;
      case TaskStatusEnum.processing:
        return ClipAppleStyle.primaryBlue;
      case TaskStatusEnum.completed:
        return ClipAppleStyle.green;
      case TaskStatusEnum.failed:
        return CupertinoColors.systemRed;
      case TaskStatusEnum.paused:
        return ClipAppleStyle.orange;
      case TaskStatusEnum.cancelled:
        return ClipAppleStyle.tertiaryLabel;
    }
  }

  String _getProgressDescription(TaskStatusEnum status, double progress) {
    if (status == TaskStatusEnum.pending) {
      return '任务已提交，等待处理...';
    } else if (status == TaskStatusEnum.processing) {
      if (progress < 0.1) {
        return '正在上传视频...';
      } else if (progress < 0.3) {
        return '正在分析视频内容...';
      } else if (progress < 0.7) {
        return '正在剪辑视频...';
      } else if (progress < 0.9) {
        return '正在生成最终视频...';
      } else {
        return '正在下载结果...';
      }
    } else if (status == TaskStatusEnum.completed) {
      return '剪辑完成！';
    } else {
      return '处理失败，请重试';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocListener<VideoClipProgressDialogBloc, VideoClipProgressDialogState>(
        listenWhen: (previous, current) {
          // 只在 shouldClose 从 false 变为 true 时触发
          return !previous.shouldClose && current.shouldClose;
        },
        listener: (context, state) {
          // 如果任务完成，延迟关闭对话框
          if (state.task?.status == TaskStatusEnum.completed &&
              context.mounted) {
            Future.delayed(const Duration(seconds: 2), () {
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            });
          } else if (state.task?.status == TaskStatusEnum.failed) {
            // 任务失败时立即关闭（用户可以选择重试）
            // 这里不自动关闭，让用户手动关闭
          }
        },
        child: BlocBuilder<VideoClipProgressDialogBloc, VideoClipProgressDialogState>(
          buildWhen: (previous, current) {
            // 只在影响 UI 的状态变化时重建，避免不必要的重建

            // 1. 任务对象引用变化（Task 没有实现 Equatable，所以引用不同即内容不同）
            if (previous.task != current.task) {
              return true;
            }

            // 2. 缩略图相关状态变化
            if (previous.thumbnailPath != current.thumbnailPath ||
                previous.isGeneratingThumbnail !=
                    current.isGeneratingThumbnail) {
              return true;
            }

            // shouldClose 不需要触发 UI 重建，只用于 BlocListener
            return false;
          },
          builder: (context, state) {
            final currentTask = state.task ?? widget.task;

            final statusColor = _getStatusColor(currentTask.status);

            return Dialog(
              backgroundColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: Container(
                width: 320,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ClipAppleStyle.sectionBackground,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: ClipAppleStyle.separator),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 标题
                    Row(
                      children: [
                        IosIconBadge(
                          icon: CupertinoIcons.scissors,
                          color: statusColor,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            '视频剪辑进度',
                            style: ClipAppleStyle.headlineStyle,
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(32, 32),
                          onPressed: () {
                            Throttles.throttle(
                              'video_clip_dialog_close_icon',
                              const Duration(milliseconds: 500),
                              () => Navigator.of(context).pop(),
                            );
                          },
                          child: const Icon(
                            CupertinoIcons.xmark_circle_fill,
                            size: 22,
                            color: ClipAppleStyle.tertiaryLabel,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 视频缩略图
                    Container(
                      width: double.infinity,
                      height: 180,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: ClipAppleStyle.pageBackground,
                      ),
                      child: state.isGeneratingThumbnail
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CupertinoActivityIndicator(),
                                  SizedBox(height: 8),
                                  Text(
                                    '生成缩略图中...',
                                    style: ClipAppleStyle.captionStyle,
                                  ),
                                ],
                              ),
                            )
                          : state.thumbnailPath != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.file(
                                File(state.thumbnailPath!),
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: ClipAppleStyle.pageBackground,
                              ),
                              child: const Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      CupertinoIcons.video_camera,
                                      size: 48,
                                      color: ClipAppleStyle.tertiaryLabel,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      '无法生成缩略图',
                                      style: ClipAppleStyle.captionStyle,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 20),

                    // 文件名
                    Text(
                      currentTask.name,
                      style: ClipAppleStyle.bodyStyle.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 16),

                    // 进度条
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _getStatusText(currentTask.status),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                            Text(
                              '${(currentTask.progress * 100).toStringAsFixed(0)}%',
                              style: ClipAppleStyle.captionStyle.copyWith(
                                color: ClipAppleStyle.label,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: currentTask.progress,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(999),
                          backgroundColor: ClipAppleStyle.separator,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            statusColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _getProgressDescription(
                            currentTask.status,
                            currentTask.progress,
                          ),
                          style: ClipAppleStyle.captionStyle,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 操作按钮
                    if (currentTask.status == TaskStatusEnum.completed)
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          color: ClipAppleStyle.primaryBlue,
                          borderRadius: BorderRadius.circular(12),
                          onPressed: () {
                            Throttles.throttle(
                              'video_clip_dialog_play',
                              const Duration(milliseconds: 500),
                              () async {
                                Navigator.of(context).pop();
                                if (currentTask is VideoClipTask &&
                                    currentTask.outputPath.isNotEmpty) {
                                  context.push(
                                    '/video/player?videoUrl=${Uri.encodeComponent(currentTask.outputPath)}&fileName=${Uri.encodeComponent(currentTask.name)}',
                                  );
                                }
                                if (currentTask is VideoSegmentDetectTask) {
                                  if (currentTask.edittingRecordId != null) {
                                    final edittingRecord =
                                        await LocalVideoStorage().findById(
                                              currentTask.edittingRecordId!,
                                            )
                                            as EdittingVideoRecord?;
                                    if (context.mounted &&
                                        edittingRecord != null) {
                                      context.push(
                                        ClipRoute.roundClip,
                                        extra: edittingRecord,
                                      );
                                    }
                                  }
                                }
                              },
                            );
                          },
                          child: Text(
                            currentTask is VideoSegmentDetectTask
                                ? '进入回合剪辑'
                                : '播放',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )
                    else if (currentTask.status == TaskStatusEnum.failed)
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          color: CupertinoColors.systemRed,
                          borderRadius: BorderRadius.circular(12),
                          onPressed: () {
                            Throttles.throttle(
                              'video_clip_dialog_retry',
                              const Duration(milliseconds: 500),
                              () {
                                Navigator.of(context).pop();
                                // 这里可以添加重试的逻辑
                              },
                            );
                          },
                          child: const Text(
                            '重试',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          color: ClipAppleStyle.pageBackground,
                          borderRadius: BorderRadius.circular(12),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          child: const Text(
                            '关闭',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ClipAppleStyle.secondaryLabel,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
