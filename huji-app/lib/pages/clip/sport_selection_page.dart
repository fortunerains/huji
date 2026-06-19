import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:huji_app/api/models/autoclip/video_models.dart';
import 'package:huji_app/models/video.dart';
import 'package:huji_app/pages/clip/apple_clip_style.dart';
import 'package:huji_app/pages/clip/types.dart';
import 'package:huji_app/router/modules/clip.dart';
import 'package:huji_app/store/video.dart';
import 'package:huji_app/utils/debounce/throttles.dart';
import 'package:huji_app/utils/logger_utils.dart';
import 'package:huji_app/widgets/file_picker/file_selection_page.dart';

class SportSelectionPage extends StatefulWidget {
  final String? videoPath;
  final String? videoName;
  final ClipMode? clipMode;

  const SportSelectionPage({
    super.key,
    this.videoPath,
    this.videoName,
    this.clipMode,
  });

  @override
  State<SportSelectionPage> createState() => _SportSelectionPageState();
}

class _SportSelectionPageState extends State<SportSelectionPage> {
  ClipMode? clipMode;

  @override
  void initState() {
    super.initState();
    // 优先使用构造函数参数，如果没有则尝试从 Get.arguments 读取（向后兼容）
    clipMode = widget.clipMode;
    if (clipMode == null) {
      final args = Get.arguments as Map<String, dynamic>?;
      if (args != null) {
        clipMode = args['clipMode'] as ClipMode?;
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _selectSport(SportType sportType) async {
    try {
      // 如果是已有视频剪辑模式，需要选择视频文件
      String? selectedVideoPath;
      if (clipMode == ClipMode.existingVideo) {
        final result = await FileSelection.selectVideos(
          context: context,
          allowMultiple: false,
        );
        if (result == null || result.isEmpty) {
          return;
        }
        selectedVideoPath = result.first.path;
      }

      final config = getDefaultConfig(sportType);
      final rawRecord = await createRawVideoRecord(
        selectedVideoPath ?? '', // 边拍边剪辑模式下可以为空
        sportType,
        config,
        clipMode: clipMode ?? ClipMode.existingVideo, // 使用传递的clipMode或默认值
      );
      if (clipMode == ClipMode.existingVideo) {
        await LocalVideoStorage().add(rawRecord);
      }
      if (mounted) {
        context.push(ClipRoute.videoEditConfig, extra: rawRecord);
      }
    } catch (e, stackTrace) {
      AppLogger().e('选择运动并创建剪辑失败: $e', stackTrace, e);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('创建剪辑失败: $e')));
      }
    }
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
              'sport_selection_back',
              const Duration(milliseconds: 500),
              () => context.pop(),
            );
          },
        ),
        title: const Text(
          '运动类型',
          style: TextStyle(
            color: ClipAppleStyle.label,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 28),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('选择运动类型', style: ClipAppleStyle.largeTitleStyle),
                  SizedBox(height: 8),
                  Text(
                    '当前版本复用原项目的回合识别逻辑，针对不同运动加载对应模型和默认剪辑参数。',
                    style: ClipAppleStyle.captionStyle,
                  ),
                ],
              ),
            ),
            if (clipMode != null)
              IosGroupedSection(
                title: '当前方式',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      children: [
                        IosIconBadge(
                          icon: clipMode == ClipMode.recordAndClip
                              ? Icons.videocam_rounded
                              : Icons.video_library_rounded,
                          color: clipMode == ClipMode.recordAndClip
                              ? ClipAppleStyle.purple
                              : ClipAppleStyle.primaryBlue,
                        ),
                        const SizedBox(width: 14),
                        Text(
                          clipMode == ClipMode.recordAndClip ? '边拍边剪' : '已有视频',
                          style: ClipAppleStyle.headlineStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            IosGroupedSection(
              title: '运动',
              children: [
                _buildSportCard(
                  sportType: SportType.pingpong,
                  title: '乒乓球',
                  subtitle: '自动识别发球、击球、捡球和回放片段',
                  icon: Icons.sports_tennis_rounded,
                  color: ClipAppleStyle.orange,
                  description: '适配单打模型，默认合并发球和击球以保留完整回合。',
                ),
                _buildSportCard(
                  sportType: SportType.badminton,
                  title: '羽毛球',
                  subtitle: '自动识别连续对打回合',
                  icon: Icons.sports_tennis_rounded,
                  color: ClipAppleStyle.green,
                  description: '适配单打模型，默认保留回合前后缓冲时间。',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSportCard({
    required SportType sportType,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String description,
  }) {
    return IosNavigationTile(
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      description: description,
      onTap: () {
        Throttles.throttle(
          'sport_select_$sportType',
          const Duration(milliseconds: 500),
          () => _selectSport(sportType),
        );
      },
    );
  }
}
